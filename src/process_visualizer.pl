% Process Graph Visualizer
% Converts natural language process descriptions into DOT graph format for visualization

:- module(process_visualizer, [
    visualize_process/2,
    generate_dot_file/3,
    generate_dot_file/4,
    view_label/2,
    create_process_graph/1,
    create_process_graph/2,
    % Session-aware multi-view generation
    create_session_views/2,         % +Session, +Domain
    create_session_views_from_actions/3, % +Session, +Domain, +InputActions
    create_session_graph/4,         % +Session, +Domain, +Actions, +Suffix
    generate_slotflow_dot/3         % +Domain, +Actions, +DotPath
]).

:- use_module(process_model).
:- use_module(process_library_registry, [available_processes/1, process_actions/2]).
:- use_module(process_ontology).
:- use_module(session_logger).
:- use_module('../data/transition_signatures').
:- use_module('../data/patterns').

:- discontiguous extract_all_entities/4.

%! get_output_path(+FileName:atom, -FullPath:atom) is det.
%  Constructs the full path for output files in test_results directory.
get_output_path(FileName, FullPath) :-
    atom_concat('test_results/', FileName, FullPath).

%! visualize_process(+ProcessDomain:atom, +OutputFile:atom) is det.
%  Main entry point: parses process domain and generates DOT visualization file.
%
%  Example:
%    ?- visualize_process(windows, 'windows.dot').
visualize_process(ProcessDomain, OutputFile) :-
    process_actions(ProcessDomain, Actions),
    generate_dot_file(ProcessDomain, Actions, OutputFile),
    format('Generated ~w visualization: ~w~n', [ProcessDomain, OutputFile]).

%! generate_dot_file(+Domain:atom, +Actions:list, +OutputFile:atom) is det.
%  Generates a DOT file for the given actions, using Domain as the view label.
generate_dot_file(Domain, Actions, OutputFile) :-
    generate_dot_file(Domain, Actions, OutputFile, Domain).

%! generate_dot_file(+Domain:atom, +Actions:list, +OutputFile:atom, +ViewLabel:atom) is det.
%  Generates a DOT file with an explicit ViewLabel shown in the PNG title.
generate_dot_file(Domain, Actions, OutputFile, ViewLabel) :-
    unreachable_action_ids_for_view(ViewLabel, Actions, UnreachableIds),
    setup_call_cleanup(
        open(OutputFile, write, Stream),
        % once/1 guarantees deterministic success so setup_call_cleanup runs the
        % close (and its buffer flush) immediately on return.  Without it, a
        % choicepoint left by any write_dot_* goal defers the close, and a
        % subsequent reader (graphviz) sees a truncated, half-flushed DOT file.
        once(( write_dot_header(Stream, Domain, ViewLabel),
               write_dot_edges(Stream, Actions, UnreachableIds),
               write_dot_clusters(Stream, Actions),
               write_dot_nodes(Stream, Actions),
               write_dot_footer(Stream)
             )),
        close(Stream)
    ).

unreachable_action_ids_for_view('Corrected — repaired', Actions, UnreachableIds) :- !,
    detect_unreachable_workflow_gate_actions(Actions, UnreachableIds).
unreachable_action_ids_for_view(_, _, []).

%! view_label(+Suffix:atom, -Label:atom) is det.
%  Human-readable title shown inside the PNG for each session view.
view_label(input,     'Input — as stated').
view_label(corrected, 'Corrected — repaired').
view_label(delta,     'Delta — inferred bridges only').
view_label(slotflow,  'Slot-flow — transition signatures').
view_label(_,         'Process view').

%! write_dot_header(+Stream, +Domain:atom) is det.
%  Writes the DOT file header with graph configuration.
write_dot_header(Stream, Domain) :-
    write_dot_header(Stream, Domain, Domain).

%! write_dot_header(+Stream, +Domain:atom, +ViewLabel:atom) is det.
%  Writes the DOT file header.  ViewLabel is shown in the PNG title so the
%  developer can immediately see which view (input / corrected / delta) they
%  are looking at.
write_dot_header(Stream, Domain, ViewLabel) :-
    get_time(Timestamp),
    format_time(string(DateStr), '%m.%d.%y', Timestamp),
    format(Stream, 'digraph ~w {~n', [Domain]),
    format(Stream, '  fontsize=10;~n', []),
    format(Stream, '  label="~w | ~w | ~w";~n', [Domain, ViewLabel, DateStr]),
    format(Stream, '  size="10,7"; ratio=compress;~n', []),
    format(Stream, '  ranksep=0.5; nodesep=0.4;~n', []),
    format(Stream, '  node [shape=box, style=filled, fillcolor=lavender, color=blue, fontsize=10];~n', []).

%! write_dot_footer(+Stream) is det.
%  Writes the DOT file footer.
write_dot_footer(Stream) :-
    format(Stream, '}~n', []).

%! write_dot_edges(+Stream, +Actions:list, +UnreachableIds:list) is det.
%  Writes process flow edges.  Original actions (id = a<digits>) are numbered
%  1, 2, 3 …  Inferred bridge/create actions are labelled with a '+' marker.
write_dot_edges(Stream, Actions, UnreachableIds) :-
    write_numbered_edges(Stream, Actions, 1, UnreachableIds).

write_numbered_edges(_, [], _, _).
write_numbered_edges(Stream, [Action|Rest], N, UnreachableIds) :-
    Action = action(Id, _, _, _, _, _, _),
    ( is_original_action_id(Id) ->
        write_action_edge(Stream, Action, N, UnreachableIds)
    ;
        write_bridge_edge(Stream, Action, N, UnreachableIds)
    ),
    N1 is N + 1,
    write_numbered_edges(Stream, Rest, N1, UnreachableIds).

%! is_original_action_id(+Id:atom) is semidet.
%  True when Id is an original (user-stated) action: a single letter followed
%  only by digits, e.g. a1, a2, w5.  Bridge/inferred ids contain underscores.
is_original_action_id(Id) :-
    atom_string(Id, S),
    \+ sub_string(S, _, _, _, "_").

%! write_action_edge(+Stream, +Action:compound, +StepN:integer, +UnreachableIds:list) is det.
%  Writes an original action as a solid bold DOT edge with its step number.
write_action_edge(Stream, action(Id, Pattern, Actor, Tool, Object, AuxObject, _Result),
                  StepN, UnreachableIds) :-
    action_edge_style(Id, Pattern, StepN, UnreachableIds, Color, Style, Label, FontSize),
    ( Tool \= '', Tool \= unknown -> Source = Tool ; Source = Actor ),
    aux_holder(AuxObject, Holder),
    ( Holder \= '', Holder \= unknown -> Target = Holder ; Target = Actor ),
    format_object_name(Object, FormattedObject),
    format(Stream, '~w -> "~w" -> ~w [color=~w, fontcolor=~w, fontsize=~w, style="~w", label="~w"];~n',
           [Source, FormattedObject, Target, Color, Color, FontSize, Style, Label]).

%! write_bridge_edge(+Stream, +Action:compound, +StepN:integer, +UnreachableIds:list) is det.
%  Writes an inferred bridge/create action as a dashed edge labelled "+<pattern>\n<N>".
write_bridge_edge(Stream, action(Id, Pattern, Actor, Tool, Object, AuxObject, _Result),
                  StepN, UnreachableIds) :-
    bridge_edge_style(Id, Pattern, StepN, UnreachableIds, Color, Style, Label, FontSize),
    ( Tool \= '', Tool \= unknown -> Source = Tool ; Source = Actor ),
    aux_holder(AuxObject, Holder),
    ( Holder \= '', Holder \= unknown -> Target = Holder ; Target = Actor ),
    format_object_name(Object, FormattedObject),
    format(Stream, '~w -> "~w" -> ~w [color=~w, fontcolor=~w, fontsize=~w, style="~w", label="~w"];~n',
           [Source, FormattedObject, Target, Color, Color, FontSize, Style, Label]).

%! aux_holder(+AuxObject, -Holder) is det.
%  The Aux slot may be a plain holder atom (e.g. `merchant`) or the richer
%  `at(Holder, Location)` convention (see §3 of docs/self_maintenance_plan.md).
%  DOT node ids cannot contain an unquoted compound term, so extract the holder
%  from `at(Holder, _)`; pass plain atoms through unchanged.
aux_holder(at(Holder, _Location), Holder) :- !.
aux_holder(Aux, Aux).

action_edge_style(Id, Pattern, StepN, UnreachableIds, firebrick, 'bold,dashed', Label, 10) :-
    memberchk(Id, UnreachableIds),
    format(atom(Label), '~w\\n~w\\nUNREACHABLE', [Pattern, StepN]), !.
action_edge_style(_Id, Pattern, StepN, _UnreachableIds, Color, bold, Label, 10) :-
    get_action_color(Pattern, Color),
    format_edge_label(Pattern, StepN, Label).

bridge_edge_style(Id, Pattern, StepN, UnreachableIds, firebrick, 'dashed,bold', Label, 9) :-
    memberchk(Id, UnreachableIds),
    format(atom(Label), '+~w\\n~w\\nUNREACHABLE', [Pattern, StepN]), !.
bridge_edge_style(_Id, Pattern, StepN, _UnreachableIds, Color, dashed, Label, 9) :-
    get_action_color(Pattern, Color),
    format(atom(Label), '+~w\\n~w', [Pattern, StepN]).

%! get_action_color(+Pattern:atom, -Color:atom) is det.
%  Assigns colors based on action patterns.
get_action_color(create, red).
get_action_color(generate, red).
get_action_color(write, red).
get_action_color(build, red).
get_action_color(modify, orange).
get_action_color(edit, orange).
get_action_color(update, orange).
get_action_color(simplify, orange).
get_action_color(compare, orange).
get_action_color(send, darkgreen).
get_action_color(deliver, darkgreen).
get_action_color(transfer, darkgreen).
get_action_color(offer, darkgreen).
get_action_color(receive, blue).
get_action_color(learn, blue).
get_action_color(get, blue).
get_action_color(review, teal).
get_action_color(monitor, teal).
get_action_color(record, teal).
get_action_color(inspect, teal).
get_action_color(execute, chocolate).
get_action_color(run, chocolate).
get_action_color(activate, chocolate).
get_action_color(install, violet).
get_action_color(place, violet).
get_action_color(deploy, violet).
get_action_color(store, violet).
get_action_color(select, purple).
get_action_color(order, purple).
get_action_color(request, purple).
get_action_color(connect, teal).
get_action_color(link, teal).
get_action_color(stream, navy).
get_action_color(display, magenta).
get_action_color(show, magenta).
get_action_color(authenticate, gold).
get_action_color(authorize, gold).
get_action_color(approve, gold).
get_action_color(_, gray).

%! format_edge_label(+Pattern:atom, +Number:integer, -Label:atom) is det.
%  Creates formatted label for edge.  \\n produces DOT newline in the rendered PNG.
format_edge_label(Pattern, Number, Label) :-
    format(atom(Label), '~w\\n~w', [Pattern, Number]).

%! format_object_name(+Object:atom, -FormattedObject:atom) is det.
%  Formats object names for display (handles compound words).
format_object_name(Object, FormattedObject) :-
    atom_string(Object, ObjectStr),
    ( sub_string(ObjectStr, Before, 1, After, "_"),
      sub_string(ObjectStr, 0, Before, _, Part1),
      RestStart is Before + 1,
      sub_string(ObjectStr, RestStart, After, 0, Part2) ->
        string_concat(Part1, " ", TempStr),
        string_concat(TempStr, Part2, FormattedStr),
        atom_string(FormattedObject, FormattedStr)
    ; FormattedObject = Object
    ).

%! write_dot_clusters(+Stream, +Actions:list) is det.
%  Writes actor clusters (subgraphs) with tools inside each cluster.
write_dot_clusters(Stream, Actions) :-
    extract_actors_and_tools(Actions, Actors, Tools),
    group_actors_with_tools(Actions, Actors, Tools, ActorGroups),
    maplist(write_actor_cluster(Stream), ActorGroups).

%! extract_actors_and_tools(+Actions:list, -Actors:list, -Tools:list) is det.
%  Extracts unique actors and their associated tools.
extract_actors_and_tools(Actions, UniqueActors, UniqueTools) :-
    findall(Actor, member(action(_, _, Actor, _, _, _, _), Actions), AllActors),
    findall(Tool, (member(action(_, _, _, Tool, _, _, _), Actions), Tool \= '', Tool \= unknown), AllTools),
    sort(AllActors, UniqueActors),
    sort(AllTools, UniqueTools).

%! group_actors_with_tools(+Actions:list, +Actors:list, +Tools:list, -Groups:list) is det.
%  Groups actors with their associated tools based on actual action usage.
group_actors_with_tools(Actions, Actors, _Tools, Groups) :-
    maplist(create_actor_group_from_actions(Actions), Actors, Groups).

%! create_actor_group_from_actions(+Actions:list, +Actor:atom, -Group:compound) is det.
%  Creates an actor group with tools actually used by that actor in the actions.
create_actor_group_from_actions(Actions, Actor, actor_group(Actor, ActorTools)) :-
    findall(Tool, 
            (member(action(_, _, Actor, Tool, _, _, _), Actions),
             Tool \= '',
             Tool \= unknown), 
            AllActorTools),
    sort(AllActorTools, ActorTools).

%! extract_all_entities(+Actions:list, -Actors:list, -Objects:list, -Tools:list) is det.
%  Extracts all unique entities from actions.
extract_all_entities(Actions, UniqueActors, UniqueObjects, UniqueTools) :-
    findall(Actor, member(action(_, _, Actor, _, _, _, _), Actions), AllActors),
    findall(Object, member(action(_, _, _, _, Object, _, _), Actions), AllObjects),
    findall(Tool, (member(action(_, _, _, Tool, _, _, _), Actions), Tool \= '', Tool \= unknown), AllTools),
    sort(AllActors, UniqueActors),
    sort(AllObjects, UniqueObjects),
    % Remove tools that are also actors to avoid conflicts
    subtract(AllTools, UniqueActors, FilteredTools),
    sort(FilteredTools, UniqueTools).

%! write_actor_cluster(+Stream, +ActorGroup:compound) is det.
%  Writes a single actor cluster to the DOT file with tools inside.
write_actor_cluster(Stream, actor_group(Actor, Tools)) :-
    format(Stream, 'subgraph cluster_~w {~n', [Actor]),
    format(Stream, '  style=filled;~n', []),
    format(Stream, '  color=lightblue;~n', []),
    format(Stream, '  fillcolor=lightcyan;~n', []),
    format(Stream, '  fontsize=12;~n', []),
    format(Stream, '  fontcolor=darkblue;~n', []),
    format(Stream, '  fontweight=bold;~n', []),
    format(Stream, '  label="~w";~n', [Actor]),
    
    % Add the actor itself as a node inside the cluster
    format(Stream, '  ~w [shape=box3d, style=filled, fillcolor=lavender, fontweight=bold];~n', [Actor]),
    
    % Add tools inside the cluster
    maplist(write_cluster_tool(Stream), Tools),
    format(Stream, '}~n', []).

%! write_cluster_tool(+Stream, +Tool:atom) is det.
%  Writes a tool node within a cluster with ellipse shape.
write_cluster_tool(Stream, Tool) :-
    format(Stream, '  ~w [shape=ellipse, style=filled, fillcolor=lightyellow];~n', [Tool]).

%! write_dot_nodes(+Stream, +Actions:list) is det.
%  Writes object node definitions (actors and tools are in clusters).
write_dot_nodes(Stream, Actions) :-
    extract_all_entities(Actions, _Actors, Objects, _Tools),
    maplist(write_object_node(Stream), Objects).

%! extract_all_entities(+Actions:list, -Actors:list, -Objects:list, -Tools:list) is det.
%  Extracts all unique entities from actions.
extract_all_entities(Actions, UniqueActors, UniqueObjects, UniqueTools) :-
    findall(Actor, member(action(_, _, Actor, _, _, _, _), Actions), AllActors),
    findall(Object, member(action(_, _, _, _, Object, _, _), Actions), AllObjects),
    findall(Tool, (member(action(_, _, _, Tool, _, _, _), Actions), Tool \= '', Tool \= unknown), AllTools),
    sort(AllActors, UniqueActors),
    sort(AllObjects, UniqueObjects),
    % Remove tools that are also actors to avoid conflicts
    subtract(AllTools, UniqueActors, FilteredTools),
    sort(FilteredTools, UniqueTools).

%! write_object_node(+Stream, +Object:atom) is det.
%  Writes an object node with component shape.
write_object_node(Stream, Object) :-
    format_object_name(Object, FormattedObject),
    format(Stream, '"~w" [shape=component, style=filled, fillcolor=lightblue];~n', [FormattedObject]).

%! create_process_graph(+Domain:atom) is det.
%  High-level predicate to create complete process visualization.
%  Creates DOT file and optionally generates PNG if 'dot' command is available.
create_process_graph(Domain) :-
    atom_concat(Domain, '.dot', DotFileName),
    atom_concat(Domain, '.png', PngFileName),
    get_output_path(DotFileName, DotFile),
    get_output_path(PngFileName, PngFile),
    
    visualize_process(Domain, DotFile),
    
    % Try to generate PNG if dot command is available
    format(atom(Command), 'dot -Tpng ~w -o ~w 2>/dev/null', [DotFile, PngFile]),
    ( catch(shell(Command), _, fail) ->
        format('Generated PNG visualization: ~w~n', [PngFile])
    ; format('DOT file created: ~w (install Graphviz to generate PNG)~n', [DotFile])
    ).

%! create_process_graph(+Domain:atom, +OutputFile:atom) is det.
%  Create process visualization with specified output file.
create_process_graph(Domain, OutputFile) :-
    get_output_path(OutputFile, FullPath),
    visualize_process(Domain, FullPath),
    format('Generated visualization: ~w~n', [FullPath]).

test_all_visualizations :-
    available_processes(Processes),
    forall(member(Process, Processes),
           create_process_graph(Process)).

% ============================================================================
% SESSION-AWARE MULTI-VIEW GENERATION
% ============================================================================

%! create_session_graph(+Session, +Domain:atom, +Actions:list, +Suffix:atom) is det.
%  Generates a DOT file named <base>-<Suffix>.dot in logs/<process>/, converts to PNG,
%  then deletes the DOT file.  Suffix should be one of:
%    input | corrected | delta | slotflow
create_session_graph(Session, Domain, Actions, Suffix) :-
    session_base_name(Session, BaseName),
    atomic_list_concat([BaseName, '-', Suffix], Stem),
    session_artifact_path(Session, Stem, dot, DotPath),
    view_label(Suffix, ViewLabel),
    generate_dot_file(Domain, Actions, DotPath, ViewLabel),
    session_dot_to_png(Session, DotPath, Suffix, _PngPath).

%! create_session_views(+Session, +Domain:atom) is det.
%  Convenience predicate — generates all four standard views for a domain
%  using the normalized actions declared in the process library.
%  Views: input (NL-parsed), corrected (repaired), delta (bridges only),
%         slotflow (transition-signature graph).
%
%  Also logs actors, objects, patterns used and transition signatures.
create_session_views(Session, Domain) :-
    process_actions(Domain, InputActions),
    create_session_views_from_actions(Session, Domain, InputActions).

create_session_views_from_actions(Session, Domain, InputActions) :-
    session_base_name(Session, BaseName),

    % --- log base entities from input ---
    extract_all_entities(InputActions, _InputActors, Objects, _Tools),
    session_log(Session, objects, Objects),
    session_log(Session, actions('INPUT ACTIONS'), InputActions),

    % --- input view ---
    create_session_graph(Session, Domain, InputActions, input),

    % --- repair process ---
    ( catch(repair_process(InputActions, CorrectedActions), _, CorrectedActions = InputActions) ->
        true ; CorrectedActions = InputActions ),

    % --- log corrected actors (may include repair-introduced actors like external_agent) ---
    extract_all_entities(CorrectedActions, CorrectedActors, _, _),
    session_log(Session, actors, CorrectedActors),

    findall(Object, member(action(_, _, _, _, Object, _, _), CorrectedActions), RawContextEntities),
    sort(RawContextEntities, ContextEntities),
    declared_entity_contexts_for_entities(ContextEntities, DeclaredContexts),
    session_log(Session, declared_entity_contexts, DeclaredContexts),

    session_log(Session, actions('CORRECTED ACTIONS'), CorrectedActions),

    detect_workflow_gate_recovery_notes(CorrectedActions, GateRecoveryNotes),
    forall(member(Note, GateRecoveryNotes),
           session_log(Session, note, Note)),

    detect_unreachable_workflow_gate_actions(CorrectedActions, UnreachableIds),
    ( UnreachableIds \= [] ->
        format(atom(UnreachableNote),
               'Unreachable downstream actions after unrecoverable gate rejection: ~w',
               [UnreachableIds]),
        session_log(Session, note, UnreachableNote)
    ; true
    ),

    % --- corrected view ---
    create_session_graph(Session, Domain, CorrectedActions, corrected),

    % --- delta view: only bridge actions added by repair ---
    maplist(arg(1), InputActions, InputIds),
    include(is_bridge_action(InputIds), CorrectedActions, BridgeActions),
    session_log(Session, actions('DELTA (INFERRED BRIDGES)'), BridgeActions),
    ( BridgeActions \= [] ->
        create_session_graph(Session, Domain, BridgeActions, delta)
    ; session_log(Session, note, 'No bridge actions were added (delta view skipped).')
    ),

    % --- repair summary ---
    length(InputActions, OrigLen),
    length(CorrectedActions, NewLen),
    Added is NewLen - OrigLen,
    session_log(Session, repair_summary, summary(OrigLen, NewLen, Added)),

    % --- per-step agent memory snapshots aligned with CNL draft section 4.9 ---
    cnl_physical_informational_reference(CnlReference),
    build_agent_memory_trace(CorrectedActions, AgentMemoryTrace),
    session_log(Session, cnl_alignment_reference, CnlReference),
    session_log(Session, agent_memory_trace, agent_memory_trace(CnlReference, AgentMemoryTrace)),
    write_agent_memory_dump(Session, BaseName, Domain, CorrectedActions, DeclaredContexts, AgentMemoryTrace, DumpPath),
    format(atom(DumpNote), 'Agent-memory Prolog dump saved: ~w', [DumpPath]),
    session_log(Session, note, DumpNote),

    % --- patterns used ---
    collect_patterns_used(CorrectedActions, PatternPairs),
    session_log(Session, patterns_used, PatternPairs),

    % --- transition signatures from data/ ---
    all_transition_signatures(Sigs),
    session_log(Session, transition_signatures, Sigs),

        slotflow_inconsistency_notes(CorrectedActions, SlotflowNotes),
        forall(member(Note, SlotflowNotes),
            session_log(Session, note, Note)),

    % --- slotflow view ---
    atomic_list_concat([BaseName, '-', slotflow], Stem),
    session_artifact_path(Session, Stem, dot, SlotflowDot),
    generate_slotflow_dot(Domain, CorrectedActions, SlotflowDot),
    session_dot_to_png(Session, SlotflowDot, slotflow, _).

%! is_bridge_action(+OriginalIds:list, +Action:compound) is semidet.
%  True when Action was not in the original action list (i.e. it is a bridge).
is_bridge_action(OriginalIds, action(Id, _, _, _, _, _, _)) :-
    \+ memberchk(Id, OriginalIds).

%! collect_patterns_used(+Actions:list, -PatternPairs:list) is det.
%  Returns list of Code-Verb pairs for patterns actually used in Actions.
collect_patterns_used(Actions, Pairs) :-
    findall(Pattern, member(action(_, Pattern, _, _, _, _, _), Actions), AllPats),
    sort(AllPats, UniquePats),
    findall(Code-Verb,
            ( member(Verb, UniquePats),
              pattern_atom(Code, Verb) ),
            Pairs).

write_agent_memory_dump(Session, BaseName, Domain, Actions, DeclaredContexts, AgentMemoryTrace, DumpPath) :-
        atomic_list_concat([BaseName, agent_memory], '-', DumpStem),
        session_artifact_path(Session, DumpStem, pl, DumpPath),
    build_agent_memory_dump_terms(Domain, Actions, DeclaredContexts, AgentMemoryTrace, DumpTerms),
        setup_call_cleanup(
                open(DumpPath, write, Stream),
                forall(member(Term, DumpTerms), portray_clause(Stream, Term)),
                close(Stream)
        ).

build_agent_memory_dump_terms(Domain, Actions, DeclaredContexts, AgentMemoryTrace,
                                                            [ cnl_alignment_reference(Path, Section),
                                                                process_domain(Domain),
                                                                corrected_actions(Actions),
                                declared_entity_contexts(DeclaredContexts),
                                step_context_alignment(StepAlignments),
                                                                agent_memory_trace(AgentMemoryTrace),
                                                                final_agent_memory(FinalSnapshots)
                                                            ]) :-
        cnl_physical_informational_reference(cnl_reference(Path, Section)),
    build_step_context_alignments(AgentMemoryTrace, StepAlignments),
        agent_memory_trace_final_snapshots(AgentMemoryTrace, FinalSnapshots).

agent_memory_trace_final_snapshots([], []).
agent_memory_trace_final_snapshots(Trace, FinalSnapshots) :-
        last(Trace, agent_memory_step(_, _, _, _, post(FinalSnapshots), _)).

build_step_context_alignments(AgentMemoryTrace, Alignments) :-
    maplist(step_context_alignment_term, AgentMemoryTrace, Alignments).

step_context_alignment_term(
    agent_memory_step(Id,
                      action(Pattern, Actor, Object, AuxObject, Result),
                      context(RuntimeKind, RuntimeBasis, _Reference),
                      _Pre,
                      _Post,
                      _Gaps),
    step_context_alignment(Id,
                           action(Pattern, Actor, ContextObject, AuxObject, Result),
                           declared(DeclaredContexts, DeclaredStatus),
                           runtime(RuntimeKind, RuntimeBasis),
                           outcome(Outcome))) :-
    trace_context_object(Object, Result, ContextObject),
    declared_context_for_object(ContextObject, DeclaredContexts, DeclaredStatus),
    compare_declared_and_runtime_context(DeclaredContexts, RuntimeKind, Outcome).

trace_context_object(Object, _Result, Object) :-
    Object \= '',
    Object \= unspecified,
    Object \= 'unspecified', !.
trace_context_object(_Object, Result, ResultObject) :-
    atom(Result),
    sub_atom(Result, 0, Before, _, ':'),
    sub_atom(Result, 0, Before, _, ResultObject),
    ResultObject \= '', !.
trace_context_object(_, _, unspecified).

declared_context_for_object(unspecified, [], undeclared).
declared_context_for_object(Object, declared_context(Domains, Contexts), declared) :-
    declared_entity_context_summary(Object, Domains, Contexts), !.
declared_context_for_object(_, [], undeclared).

compare_declared_and_runtime_context([], _, no_declared_context).
compare_declared_and_runtime_context(declared_context(_Domains, Contexts), RuntimeKind, match) :-
    memberchk(RuntimeKind, Contexts), !.
compare_declared_and_runtime_context(declared_context(_Domains, Contexts), _RuntimeKind, compatible_mixed) :-
    memberchk(mixed, Contexts), !.
compare_declared_and_runtime_context(_, _, mismatch).

% ============================================================================
% SLOTFLOW DIAGRAM GENERATOR
% ============================================================================

%! generate_slotflow_dot(+Domain:atom, +Actions:list, +OutputFile:atom) is det.
%  Generates a Graphviz DOT file showing slot-flow transition signatures.
%  Each pattern pair with a known transition_signature/3 is rendered as
%  two ATCOR record-nodes connected by slot-index arrows.
%  Nodes and edges are coloured by the actor that performs each pattern.
generate_slotflow_dot(Domain, Actions, OutputFile) :-
    % Build actor -> colour mapping for declared (non-external) actors
    findall(Actor, (member(action(_, _, Actor, _, _, _, _), Actions),
                    Actor \= external_agent), AllActors),
    sort(AllActors, UniqueActors),
    actor_color_palette(Palette),
    pair_actor_colors(UniqueActors, Palette, DeclaredColors),
    % external_agent gets a fixed goldenrod+dashed style; only included when present
    ( member(action(_, _, external_agent, _, _, _, _), Actions) ->
        ActorColors = [external_agent-goldenrod | DeclaredColors]
    ;
        ActorColors = DeclaredColors
    ),

    adjacent_action_transitions(Actions, Transitions),
    findall(Missing,
            missing_slotflow_transition(Transitions, Missing),
            MissingTransitions),
    length(MissingTransitions, MissingCount),

    open(OutputFile, write, Stream),
    setup_call_cleanup(
        true,
        ( format(Stream, 'digraph slotflow_~w {~n', [Domain]),
          format(Stream, '  node [shape=record, height=0.1, fontsize=9];~n', []),
          format(Stream, '  rankdir=TB;~n', []),
          format(Stream, '  size="8,6"; ratio=compress;~n', []),
          format(Stream, '  ranksep=0.5; nodesep=0.4;~n', []),
          write_slotflow_label(Stream, Domain, MissingCount),
          format(Stream, '  fontsize=10;~n', []),
          write_slotflow_nodes(Stream, Actions, ActorColors),
          write_slotflow_transition_edges(Stream, Transitions, ActorColors),
          write_slotflow_inconsistency_note(Stream, MissingTransitions),
          write_actor_legend(Stream, ActorColors),
          format(Stream, '}~n', [])
        ),
        close(Stream)
    ),
    !.

%! write_slotflow_label(+Stream, +Domain:atom, +MissingCount:integer) is det.
%  Writes the graph label and surfaces missing-signature counts directly in the view.
write_slotflow_label(Stream, Domain, 0) :-
    format(Stream, '  label="Slot-Flow Transition Signatures: ~w";~n', [Domain]).
write_slotflow_label(Stream, Domain, MissingCount) :-
    format(Stream,
           '  label="Slot-Flow Transition Signatures: ~w\\nMissing transition signatures: ~w";~n',
           [Domain, MissingCount]).

%! actor_color_palette(-Colors:list) is det.
%  Ordered list of distinct colours for actor assignment.
actor_color_palette([coral, dodgerblue, limegreen, gold,
                     mediumorchid, tomato, steelblue, darkorange,
                     teal, sienna]).

%! pair_actor_colors(+Actors:list, +Palette:list, -Pairs:list) is det.
%  Zips actors with palette colours; grey fallback when palette is exhausted.
pair_actor_colors([], _, []).
pair_actor_colors([A|As], [C|Cs], [A-C|Rest]) :-
    pair_actor_colors(As, Cs, Rest).
pair_actor_colors([A|As], [], [A-gray|Rest]) :-
    pair_actor_colors(As, [], Rest).

%! actor_color(+Actor:atom, +ActorColors:list, -Color:atom) is det.
%  Looks up colour for an actor.
actor_color(Actor, ActorColors, Color) :-
    member(Actor-Color, ActorColors), !.
actor_color(_, _, gray).

%! write_slotflow_nodes(+Stream, +Actions:list, +ActorColors:list) is det.
%  Writes one ATCOR record node per action occurrence so the slotflow view
%  preserves the executable process order instead of collapsing repeated patterns.
write_slotflow_nodes(Stream, Actions, ActorColors) :-
    write_numbered_slotflow_nodes(Stream, Actions, ActorColors, 1).

write_numbered_slotflow_nodes(_, [], _, _).
write_numbered_slotflow_nodes(Stream, [Action|Rest], ActorColors, StepN) :-
    write_slotflow_node(Stream, ActorColors, StepN, Action),
    StepN1 is StepN + 1,
    write_numbered_slotflow_nodes(Stream, Rest, ActorColors, StepN1).

%! adjacent_action_transitions(+Actions:list, -Transitions:list) is det.
%  Returns adjacent action pairs together with their 1-based step numbers.
adjacent_action_transitions(Actions, Transitions) :-
    adjacent_action_transitions(Actions, 1, Transitions).

adjacent_action_transitions([], _, []).
adjacent_action_transitions([_], _, []).
adjacent_action_transitions([FromAction, ToAction|Rest], FromStep,
                            [step_transition(FromStep, FromAction, ToStep, ToAction)|Transitions]) :-
    ToStep is FromStep + 1,
    adjacent_action_transitions([ToAction|Rest], ToStep, Transitions).

%! missing_slotflow_transition(+Transitions:list, -Missing:compound) is nondet.
%  True for each adjacent action pair that has no declared transition signature.
missing_slotflow_transition(Transitions,
                            missing_transition(FromStep, FromId, FromPattern,
                                               ToStep, ToId, ToPattern)) :-
    member(step_transition(FromStep,
                           FromAction,
                           ToStep,
                           ToAction),
           Transitions),
    FromAction = action(FromId, FromPattern, _, _, _, _, _),
    ToAction = action(ToId, ToPattern, _, _, _, _, _),
    \+ transition_signature_for_actions(FromAction, ToAction, _).

%! slotflow_inconsistency_notes(+Actions:list, -Notes:list) is det.
%  Summarizes missing slotflow signatures for session logging.
slotflow_inconsistency_notes(Actions, []) :-
    adjacent_action_transitions(Actions, Transitions),
    \+ missing_slotflow_transition(Transitions, _), !.
slotflow_inconsistency_notes(Actions, [Note]) :-
    adjacent_action_transitions(Actions, Transitions),
    findall(Missing,
            missing_slotflow_transition(Transitions, Missing),
            MissingTransitions),
    length(MissingTransitions, MissingCount),
    findall(FromPattern-ToPattern,
            member(missing_transition(_, _, FromPattern, _, _, ToPattern), MissingTransitions),
            RawPairs),
    sort(RawPairs, UniquePairs),
    length(UniquePairs, UniqueCount),
    format(atom(Note),
           'Slotflow inconsistency: ~w adjacent transitions are missing slotflow signatures across ~w unique pattern pairs: ~w',
           [MissingCount, UniqueCount, UniquePairs]).

%! write_slotflow_transition_edges(+Stream, +Transitions:list, +ActorColors:list) is det.
%  Writes slotflow edges for each adjacent action pair. Missing signatures are
%  rendered as explicit firebrick fallback edges instead of being omitted.
write_slotflow_transition_edges(Stream, Transitions, ActorColors) :-
    forall(member(Transition, Transitions),
           write_slotflow_transition_edge(Stream, Transition, ActorColors)).

write_slotflow_transition_edge(Stream,
                               step_transition(_FromStep,
                           FromAction,
                                               _ToStep,
                           ToAction),
                               ActorColors) :-
    FromAction = action(FromId, FromPattern, FromActor, _, _, _, _),
    ToAction = action(ToId, ToPattern, _, _, _, _, _),
    actor_color(FromActor, ActorColors, Color),
    findall(SourceSlot-TargetSlot,
        transition_slot_map_for_actions(FromAction, ToAction, SourceSlot, TargetSlot),
            SlotMaps),
    ( SlotMaps \= [] ->
        forall(member(SourceSlot-TargetSlot, SlotMaps),
               format(Stream, '  ~w:~w -> ~w:~w [color=~w, style=bold];~n',
                      [FromId, SourceSlot, ToId, TargetSlot, Color]))
    ; format(Stream,
             '  ~w:4 -> ~w:0 [color=firebrick, fontcolor=firebrick, style="dashed,bold", label="missing ~w->~w"];~n',
             [FromId, ToId, FromPattern, ToPattern])
    ).

%! write_slotflow_inconsistency_note(+Stream, +MissingTransitions:list) is det.
%  Adds a note node summarizing missing transition signatures when present.
write_slotflow_inconsistency_note(_, []) :- !.
write_slotflow_inconsistency_note(Stream, MissingTransitions) :-
    length(MissingTransitions, MissingCount),
    slotflow_missing_summary(MissingTransitions, Summary),
    format(Stream,
           '  slotflow_warning [shape=note, color=firebrick, fontcolor=firebrick, label="slotflow inconsistency\\nmissing signatures: ~w\\n~w"];~n',
           [MissingCount, Summary]).

slotflow_missing_summary(MissingTransitions, Summary) :-
    findall(Line,
            ( member(missing_transition(FromStep, _FromId, FromPattern, ToStep, _ToId, ToPattern),
                     MissingTransitions),
              format(atom(Line), '~w:~w -> ~w:~w', [FromStep, FromPattern, ToStep, ToPattern])
            ),
            AllLines),
    limit_missing_summary_lines(AllLines, LimitedLines),
    atomic_list_concat(LimitedLines, '\\n', Summary).

limit_missing_summary_lines(Lines, LimitedLines) :-
    length(Prefix, 6),
    append(Prefix, _Rest, Lines), !,
    append(Prefix, ['...'], LimitedLines).
limit_missing_summary_lines(Lines, Lines).

%! write_slotflow_node(+Stream, +ActorColors:list, +StepN:integer, +Action:compound) is det.
%  Writes a single ATCOR record node for one action occurrence.
%  - Real domain actors: solid fill in their palette colour.
%  - external_agent: dashed border in goldenrod to signal inferred/external origin.
%  - Unknown actor (pattern not matched): light gray with dark gray text (readable).
write_slotflow_node(Stream, ActorColors, StepN,
                    action(Id, Pattern, Actor, _, _, _, _)) :-
    actor_color(Actor, ActorColors, Color),
    ( Color \= gray ->
        ( Actor = external_agent ->
            format(Stream,
                '  ~w [label="~w:~w|<0>A|<1>T|<2>C|<3>O|<4>R", style="filled,dashed", fillcolor=~w, color=~w, fontcolor=black];~n',
                [Id, StepN, Pattern, Color, Color])
        ;
            format(Stream,
                '  ~w [label="~w:~w|<0>A|<1>T|<2>C|<3>O|<4>R", style=filled, fillcolor=~w, color=~w, fontcolor=black];~n',
                [Id, StepN, Pattern, Color, Color])
        )
    ;
        format(Stream,
            '  ~w [label="~w:~w|<0>A|<1>T|<2>C|<3>O|<4>R", style="filled,dashed", fillcolor=lightgray, color=silver, fontcolor=dimgray];~n',
            [Id, StepN, Pattern])
    ).

%! write_actor_legend(+Stream, +ActorColors:list) is det.
%  Writes a small legend cluster showing a coloured circle and actor name for each actor.
write_actor_legend(Stream, ActorColors) :-
    format(Stream, '  subgraph cluster_legend {~n', []),
    format(Stream, '    style=dotted; color=gray; label="Actors"; fontsize=9;~n', []),
    format(Stream, '    node [shape=circle, width=0.3, height=0.3, fixedsize=true, fontsize=9, style=filled];~n', []),
    maplist(write_legend_node(Stream), ActorColors),
    format(Stream, '  }~n', []).

%! write_legend_node(+Stream, +Pair:atom-atom) is det.
%  Writes one legend entry: borderless filled circle + actor name as external label.
write_legend_node(Stream, Actor-Color) :-
    format(atom(NodeId), 'leg_~w', [Actor]),
    format(Stream, '    ~w [fillcolor=~w, color=~w, label="", xlabel="~w", fontcolor=black];~n',
           [NodeId, Color, Color, Actor]).

%! slot_color(+Pattern:atom, -Color:atom) is det.
%  Legacy colour map kept for backward compatibility (not used by slotflow).
slot_color(send,     red).
slot_color(transfer, red).
slot_color(generate, red).
slot_color(simplify, orange).
slot_color(receive,  blue).
slot_color(learn,    blue).
slot_color(pay,      darkviolet).
slot_color(run,      chocolate).
slot_color(install,  darkviolet).
slot_color(activate, darkgreen).
slot_color(_,        gray).