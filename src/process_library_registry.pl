:- module(process_library_registry, [
    available_process/1,
    available_processes/1,
    process_actions/2,
    process_structured_actions/2,
    process_metadata/3,
    process_module/2,
    process_session_name/2,
    process_log_dir_name/2,
    resolve_process_selection/2
]).

:- use_module(library(lists)).
:- use_module(process_model, [flatten_process_actions/2]).

process_spec_glob(Glob) :-
    module_property(process_library_registry, file(ThisFile)),
    file_directory_name(ThisFile, SrcDir),
    directory_file_path(SrcDir, '../process_library/*/*.pl', Glob).

process_spec_files(Files) :-
    process_spec_glob(Glob),
    expand_file_name(Glob, RawFiles),
    maplist(normalize_process_spec_file, RawFiles, Files).

normalize_process_spec_file(RawFile, File) :-
    absolute_file_name(RawFile, File, [file_errors(fail), access(read)]).

ensure_process_specs_loaded :-
    process_spec_files(Files),
    forall(member(File, Files),
           load_files(File, [if(not_loaded), imports([])])).

process_module(Domain, Module) :-
    ensure_process_specs_loaded,
    process_spec_files(Files),
    member(File, Files),
    module_property(Module, file(File)),
    catch(Module:process_metadata(domain, Domain), _, fail).

available_process(Domain) :-
    process_module(Domain, _).

available_processes(Processes) :-
    setof(Domain, available_process(Domain), Processes).

%! process_structured_actions(+Domain:atom, -StructuredActions:list) is det.
%  Returns the structured action list for Domain, which may contain
%  exclusive_branch/2 terms at gate points.
process_structured_actions(Domain, StructuredActions) :-
    process_module(Domain, Module),
    Module:normalized_actions(StructuredActions).

%! process_actions(+Domain:atom, -FlatActions:list) is det.
%  Returns a flat list of action/7 terms for Domain.  Any exclusive_branch/2
%  terms in the structured form are expanded by taking only the first (primary)
%  arm, ensuring backward compatibility with the linear engine.
process_actions(Domain, FlatActions) :-
    process_structured_actions(Domain, StructuredActions),
    flatten_process_actions(StructuredActions, FlatActions).

process_metadata(Domain, Key, Value) :-
    process_module(Domain, Module),
    Module:process_metadata(Key, Value).

process_session_name(Domain, SessionName) :-
    ( process_metadata(Domain, session, SessionName) ->
        true
    ; SessionName = Domain
    ).

process_log_dir_name(Domain, LogDirName) :-
    process_session_name(Domain, LogDirName).

resolve_process_selection(Selection, Domain) :-
    selection_atom(Selection, SelectionAtom),
    available_process(Domain),
    ( SelectionAtom = Domain
    ; process_session_name(Domain, SelectionAtom)
    ).

selection_atom(Selection, Selection) :-
    atom(Selection), !.
selection_atom(Selection, SelectionAtom) :-
    string(Selection),
    atom_string(SelectionAtom, Selection).