% session_logger.pl — Process correction session observability module
%
% Manages a named session that accumulates structured observations during
% cooperative developer-Copilot process modelling work.  At close it writes
% a timestamped log file and produces PNG images (via Graphviz) in logs/.
%
% Session naming convention
%   base name : <process>-<YYYY-MM-DD>-<HH-MM-SS>
%   log file  : logs/<base>.log
%   images    : logs/<base>-<suffix>.png    (DOT removed after conversion)
%
% Standard suffixes
%   input      — original / as-stated process
%   corrected  — repaired process (all actions)
%   delta      — inferred additions only
%   slotflow   — slot-flow transition-signature graph
%
% Usage
%   session_open(windows, S),
%   session_log(S, actors, [microsoft, user]),
%   session_dot_to_png(S, 'tmp/w-input.dot', input, _),
%   session_close(S).

:- module(session_logger, [
    session_open/2,         % +ProcessName:atom, -Session:compound
    session_close/1,        % +Session
    session_log/3,          % +Session, +Category:atom, +Data
    session_dot_to_png/4,   % +Session, +DotPath:atom, +Suffix:atom, -PngPath:atom
    session_base_name/2,    % +Session, -BaseName:atom
    logs_dir/1,             % -Dir:atom
    process_logs_dir/2,     % +ProcessName:atom, -Dir:atom
    session_artifact_dir/2, % +Session, -Dir:atom
    session_artifact_path/4 % +Session, +Stem:atom, +Ext:atom, -Path:atom
]).

:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(dot_review).

% ============================================================================
% CONFIGURATION
% ============================================================================

%! logs_dir(-Dir:atom) is det.
%  Returns the path to the logs directory (relative to workspace root).
logs_dir('logs').

process_logs_dir(ProcessName, Dir) :-
    logs_dir(BaseDir),
    atomic_list_concat([BaseDir, '/', ProcessName], Dir).

session_artifact_dir(session(SessionId), Dir) :-
    sl_meta(SessionId, process_name, ProcessName),
    process_logs_dir(ProcessName, Dir).

session_artifact_path(Session, Stem, Ext, Path) :-
    session_artifact_dir(Session, Dir),
    atomic_list_concat([Dir, '/', Stem, '.', Ext], Path).

% ============================================================================
% INTERNAL STATE  (assertz/retractall — session-scoped)
% ============================================================================

:- dynamic sl_meta/3.       % sl_meta(SessionId, Key, Value)
:- dynamic sl_entry/3.      % sl_entry(SessionId, Category, Data)
:- dynamic sl_image/2.      % sl_image(SessionId, PngPath)
:- dynamic sl_dot/2.        % sl_dot(SessionId, DotPath)  — kept alongside PNG
:- dynamic sl_counter/1.    % sl_counter(N)  — global gensym fallback

% ============================================================================
% SESSION LIFECYCLE
% ============================================================================

%! session_open(+ProcessName:atom, -Session:compound) is det.
%  Opens a new session.  Creates logs/ and logs/<process>/ when absent.
%  Session is an opaque compound session(Id).
session_open(ProcessName, session(SessionId)) :-
    make_session_id(SessionId),
    get_time(TS),
    format_time(atom(DateStr), '%Y-%m-%d', TS),
    format_time(atom(TimeStr), '%H-%M-%S', TS),
    assertz(sl_meta(SessionId, process_name, ProcessName)),
    assertz(sl_meta(SessionId, date, DateStr)),
    assertz(sl_meta(SessionId, time, TimeStr)),
    logs_dir(Dir),
    ( exists_directory(Dir) -> true ; make_directory(Dir) ),
    process_logs_dir(ProcessName, ProcessDir),
    ( exists_directory(ProcessDir) -> true ; make_directory(ProcessDir) ),
    session_base_name(session(SessionId), BaseName),
    format('[LOG] Session opened: ~w~n', [BaseName]).

%! session_close(+Session) is det.
%  Flushes all buffered log entries to logs/<process>/<base>.log, then cleans state.
session_close(Session) :-
    session_base_name(Session, BaseName),
    session_artifact_path(Session, BaseName, log, LogPath),
    open(LogPath, write, Stream),
    write_log_header(Stream, BaseName),
    Session = session(SessionId),
    write_all_entries(Stream, SessionId),
    write_images_section(Stream, SessionId),
    write_dot_review_section(Stream, SessionId),
    close(Stream),
    % clean up dynamic state
    retractall(sl_entry(SessionId, _, _)),
    retractall(sl_image(SessionId, _)),
    retractall(sl_dot(SessionId, _)),
    retractall(sl_meta(SessionId, _, _)),
    format('[LOG] Session closed, log: ~w~n', [LogPath]).

% ============================================================================
% LOGGING API
% ============================================================================

%! session_log(+Session, +Category:atom, +Data) is det.
%  Buffers a labelled observation for this session.
%  Category atoms used by write_log_entry/3 for formatting:
%    actors, objects, actions(Label), repair_pass, patterns_used,
%    transition_signatures, note
%  Unknown categories are written as raw terms.
session_log(session(SessionId), Category, Data) :-
    assertz(sl_entry(SessionId, Category, Data)).

% ============================================================================
% IMAGE MANAGEMENT
% ============================================================================

%! session_dot_to_png(+Session, +DotPath:atom, +Suffix:atom, -PngPath:atom) is det.
%  Converts an existing DOT file to PNG in logs/<process>/, records the path, then
%  deletes the DOT file.  If Graphviz is unavailable the DOT is kept in place
%  and a warning is printed.
session_dot_to_png(Session, DotPath, Suffix, PngPath) :-
    session_base_name(Session, BaseName),
    atomic_list_concat([BaseName, '-', Suffix], Stem),
    session_artifact_path(Session, Stem, png, PngPath),
    format(atom(Cmd), 'dot -Tpng "~w" -o "~w"', [DotPath, PngPath]),
    ( catch(shell(Cmd, RetCode), _, RetCode = 1),
      RetCode =:= 0 ->
        ( Session = session(SessionId),
          assertz(sl_image(SessionId, PngPath)),
          assertz(sl_dot(SessionId, DotPath)),
          format('[LOG] Image saved: ~w~n', [PngPath]),
          format('[LOG] DOT source kept: ~w~n', [DotPath])
        )
    ;
        format('[LOG] Warning: dot returned error or not found; DOT kept: ~w~n', [DotPath])
    ).

% ============================================================================
% QUERY HELPERS
% ============================================================================

%! session_base_name(+Session:compound, -BaseName:atom) is det.
%  Returns the canonical base name for file naming:  process-date-time-sessionid
%  The unique SessionId suffix guarantees that two sessions opened within the
%  same wall-clock second (which share process-date-time) never collide on
%  artifact filenames.  Without it, concurrent same-second sessions clobber each
%  other's DOT/PNG/dump artifacts mid-run, producing nondeterministic
%  "source_sink ... does not exist" errors in the aggregate test gate.
session_base_name(session(SessionId), BaseName) :-
    sl_meta(SessionId, process_name, Name),
    sl_meta(SessionId, date, Date),
    sl_meta(SessionId, time, Time),
    atomic_list_concat([Name, Date, Time, SessionId], '-', BaseName).

% ============================================================================
% LOG FILE WRITING
% ============================================================================

write_log_header(Stream, BaseName) :-
    format(Stream, '=== Session: ~w ===~n~n', [BaseName]).

write_all_entries(Stream, SessionId) :-
    forall(
        sl_entry(SessionId, Category, Data),
        write_log_entry(Stream, Category, Data)
    ).

write_images_section(Stream, SessionId) :-
    findall(P, sl_image(SessionId, P), PngPaths),
    findall(D, sl_dot(SessionId, D), DotPaths),
    ( PngPaths \= [] ->
        format(Stream, '--- IMAGES GENERATED ---~n', []),
        forall(member(P, PngPaths), format(Stream, '  ~w~n', [P])),
        nl(Stream)
    ; true
    ),
    ( DotPaths \= [] ->
        format(Stream, '--- DOT SOURCES ---~n', []),
        forall(member(D, DotPaths), format(Stream, '  ~w~n', [D])),
        nl(Stream)
    ; true
    ).

write_dot_review_section(Stream, SessionId) :-
        findall(D, sl_dot(SessionId, D), DotPaths),
        ( DotPaths = [] ->
                true
        ; review_dot_files(DotPaths, Findings),
            format(Stream, '--- DOT PRE-REVIEW ---~n', []),
            ( Findings = [] ->
                    format(Stream, '  no inconsistencies detected~n~n', [])
            ; forall(member(file_findings(Path, FileFindings), Findings),
                             ( format(Stream, '  ~w~n', [Path]),
                                 forall(member(Finding, FileFindings),
                                                format(Stream, '    - ~w~n', [Finding]))
                             )),
                nl(Stream)
            )
        ).

%! write_log_entry(+Stream, +Category:atom, +Data) is det.
write_log_entry(Stream, actors, Actors) :-
    format(Stream, '--- PROCESS ACTORS ---~n', []),
    forall(member(A, Actors), format(Stream, '  ~w~n', [A])),
    nl(Stream).

write_log_entry(Stream, objects, Objects) :-
    format(Stream, '--- PROCESS OBJECTS ---~n', []),
    forall(member(O, Objects), format(Stream, '  ~w~n', [O])),
    nl(Stream).

write_log_entry(Stream, actions(Label), Actions) :-
    length(Actions, N),
    format(Stream, '--- ~w (~w actions) ---~n', [Label, N]),
    forall(member(A, Actions), format(Stream, '  ~w~n', [A])),
    nl(Stream).

write_log_entry(Stream, repair_pass, repair(Pass, Count, Bridges)) :-
    format(Stream, '--- REPAIR PASS ~w: ~w bridge(s) inserted ---~n', [Pass, Count]),
    forall(member(B, Bridges), format(Stream, '  [+] ~w~n', [B])),
    nl(Stream).

write_log_entry(Stream, patterns_used, PatternPairs) :-
    format(Stream, '--- PATTERNS USED ---~n', []),
    forall(
        member(Code-Verb, PatternPairs),
        format(Stream, '  ~w -> ~w~n', [Verb, Code])
    ),
    nl(Stream).

write_log_entry(Stream, transition_signatures, Sigs) :-
    format(Stream, '--- TRANSITION SIGNATURES ---~n', []),
    forall(
        member(sig(From, To, Enc), Sigs),
        format(Stream, '  ~w -> ~w : ~w~n', [From, To, Enc])
    ),
    nl(Stream).

write_log_entry(Stream, cnl_alignment_reference, cnl_reference(Path, Section)) :-
    format(Stream, '--- CNL ALIGNMENT REFERENCE ---~n', []),
    format(Stream, '  path: ~w~n', [Path]),
    format(Stream, '  section: ~w~n~n', [Section]).

write_log_entry(Stream, agent_memory_trace, agent_memory_trace(cnl_reference(Path, Section), Trace)) :-
    format(Stream, '--- AGENT MEMORY TRACE ---~n', []),
    format(Stream, '  aligned with: ~w (~w)~n', [Path, Section]),
    forall(member(Step, Trace), write_agent_memory_step(Stream, Step)),
    nl(Stream).

write_log_entry(Stream, knowledge_trace, Trace) :-
    format(Stream, '--- KNOWLEDGE TRACE ---~n', []),
    forall(
        member(step_trace(Id, Pat, Actor, gaps(Gaps)), Trace),
        write_trace_step(Stream, Id, Pat, Actor, Gaps)
    ),
    nl(Stream).

write_log_entry(Stream, repair_summary, summary(OrigLen, NewLen, Added)) :-
    format(Stream,
        '--- REPAIR SUMMARY ---~n  input: ~w actions  corrected: ~w actions  delta: ~w bridge(s)~n~n',
        [OrigLen, NewLen, Added]).

write_log_entry(Stream, ontology_entities, Entities) :-
    format(Stream, '--- INPUT ONTOLOGY ENTITIES ---~n', []),
    forall(
        member(entity(E, Class), Entities),
        format(Stream, '  ~w : ~w~n', [E, Class])
    ),
    nl(Stream).

write_log_entry(Stream, declared_entity_contexts, Contexts) :-
    format(Stream, '--- DECLARED ENTITY CONTEXTS ---~n', []),
    ( Contexts = [] ->
        format(Stream, '  none declared for current entities~n', [])
    ; forall(
          member(entity_context(Entity, Context, Domain), Contexts),
          format(Stream, '  ~w : ~w (~w)~n', [Entity, Context, Domain])
      )
    ),
    nl(Stream).

write_log_entry(Stream, note, Text) :-
    format(Stream, '[note] ~w~n~n', [Text]).

write_log_entry(Stream, Category, Data) :-
    format(Stream, '--- ~w ---~n~w~n~n', [Category, Data]).

% Internal helper for knowledge trace step
write_trace_step(Stream, Id, Pat, Actor, []) :-
    format(Stream, '  ~w  ~w  ~w  (no gaps)~n', [Id, Pat, Actor]).
write_trace_step(Stream, Id, Pat, Actor, Gaps) :-
    Gaps \= [],
    format(Stream, '  ~w  ~w  ~w  GAP: ~w~n', [Id, Pat, Actor, Gaps]).

write_agent_memory_step(Stream,
                        agent_memory_step(Id,
                                          action(Pattern, Actor, Object, AuxObject, Result),
                                          context(Kind, Basis, _Reference),
                                          pre(PreSnapshots),
                                          post(PostSnapshots),
                                          gaps(Gaps))) :-
    format(Stream, '  step ~w  ~w  actor=~w  object=~w  aux=~w  result=~w~n',
           [Id, Pattern, Actor, Object, AuxObject, Result]),
    format(Stream, '    context: ~w (~w)~n', [Kind, Basis]),
    format(Stream, '    pre: ~q~n', [PreSnapshots]),
    format(Stream, '    post: ~q~n', [PostSnapshots]),
    format(Stream, '    gaps: ~q~n', [Gaps]).

% ============================================================================
% INTERNAL UTILITIES
% ============================================================================

%! make_session_id(-Id:atom) is det.
%  Generates a unique session identifier atom using gensym when available,
%  falling back to an internal counter otherwise.
make_session_id(Id) :-
    ( catch(gensym(sess_, Id), _, fail) -> true
    ;
        ( retract(sl_counter(N)) -> N1 is N + 1 ; N1 = 1 ),
        assertz(sl_counter(N1)),
        atomic_list_concat([sess_, N1], Id)
    ).
