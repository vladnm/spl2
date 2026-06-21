% cnl_ontology.pl — Prolog translation of docs/cnl_ontology.ttl
%
% This file is the RUNTIME representation of the CNL Ontology of Semantics.
% It is derived mechanically from docs/cnl_ontology.ttl and must be kept in
% sync with it.  The canonical source is the TTL file; this file is the
% compiled view loaded by the semantic engine at startup.
%
% Predicates exported by this module:
%
%   cnl_ontology_version/1       — version string of this specification
%   fundamental_pattern/1        — atom: one of the six fundamental types
%   verb_pattern/2               — (PatternAtom, Fundamental)
%   movement_direction/2         — (PatternAtom, Direction)
%   synonym/2                    — (PatternAtom, SurfaceVerbAtom)
%   agent_memory_rule/3          — (Fundamental, UpdatesKnows, UpdatesHas)
%   decision_gate_mode/2         — (PatternAtom, Mode)  object_directed | action_directed
%   disposition_state/1          — pending | approved | rejected | blocked
%   agent_class_type/1           — atom: one of the five agent classes
%   artifact_class/1             — confirms Artifact as excluded from Actor slot
%   result_type/2                — (PatternAtom, ResultType)
%   is_source_movement/1         — semidet: pattern is a movement source
%   is_receptor_movement/1       — semidet: pattern is a movement receptor
%   is_process_control/1         — semidet: pattern is process control or gate
%   is_decision_gate/1           — semidet: pattern is a decision gate
%   is_creation/1                — semidet
%   is_perception/1              — semidet
%   is_info_processing/1         — semidet
%
% CNL Publication Draft reference: Sections 4.6–4.12

:- module(cnl_ontology, [
    cnl_ontology_version/1,
    fundamental_pattern/1,
    verb_pattern/2,
    movement_direction/2,
    synonym/2,
    agent_memory_rule/3,
    decision_gate_mode/2,
    disposition_state/1,
    agent_class_type/1,
    artifact_class/1,
    result_type/2,
    is_source_movement/1,
    is_receptor_movement/1,
    is_process_control/1,
    is_decision_gate/1,
    is_creation/1,
    is_perception/1,
    is_info_processing/1
]).

% ---------------------------------------------------------------------------
% Version
% ---------------------------------------------------------------------------

%! cnl_ontology_version(?Version:atom) is det.
%  Version string of this ontology file. Logged in every session header.
cnl_ontology_version('0.1-2026-06').

% ---------------------------------------------------------------------------
% Fundamental patterns  (Level 1)
% ---------------------------------------------------------------------------

%! fundamental_pattern(?F:atom) is nondet.
%  True for each of the six fundamental process pattern types.
fundamental_pattern(creation).
fundamental_pattern(destruction).
fundamental_pattern(movement).
fundamental_pattern(info_processing).
fundamental_pattern(process_control).
fundamental_pattern(perception).

% decision_gate is a sub-type of process_control; it is also a fundamental
% for classification purposes so engine rules can match it directly.
fundamental_pattern(decision_gate).

% ---------------------------------------------------------------------------
% Verb-pattern to fundamental mapping  (Level 2 → Level 1)
% ---------------------------------------------------------------------------

%! verb_pattern(?PatternAtom:atom, ?Fundamental:atom) is nondet.
%  Maps each pattern-code atom to its Level-1 fundamental pattern.
%  PatternAtom is the atom used in the action/7 Pattern slot.

% --- Creation ---
verb_pattern(generate,   creation).
verb_pattern(export,     creation).
verb_pattern(propose,    creation).

% --- Destruction ---
%  (No dedicated pattern code yet in patterns.pl — edge case noted in ontology.
%   To be added when a destruction-class process is modelled.)

% --- Movement — source side ---
verb_pattern(send,       movement).
verb_pattern(notify,     movement).
verb_pattern(deliver,    movement).
verb_pattern(ship,       movement).
verb_pattern(transfer,   movement).
verb_pattern(show,       movement).
verb_pattern(stream,     movement).
verb_pattern(offer,      movement).

% --- Movement — receptor side ---
verb_pattern(receive,    movement).
verb_pattern(pick_up,    movement).
verb_pattern(install,    movement).
verb_pattern(request,    movement).
verb_pattern(order,      movement).
verb_pattern(import,     movement).
verb_pattern(pay,        movement).

% --- Information Processing ---
verb_pattern(review,     info_processing).
verb_pattern(monitor,    info_processing).
verb_pattern(compare,    info_processing).
verb_pattern(inspect,    info_processing).
verb_pattern(record,     info_processing).
verb_pattern(store,      info_processing).
verb_pattern(modify,     info_processing).
verb_pattern(select,     info_processing).
verb_pattern(connect,    info_processing).
verb_pattern(has,        info_processing).   % ontological/structural — edge case

% --- Information Processing — self-maintenance pipeline (Phase 5 / F2) ---
verb_pattern(detect,     info_processing).   % gap detection (self_inspect)
verb_pattern(sort,       info_processing).   % topological ordering (topo_sorter)
verb_pattern(prune,      info_processing).   % edge pruning (causal_grapher)
verb_pattern(resolve,    info_processing).   % phantom-bridge suppression (repair_loop)
verb_pattern(test,       info_processing).   % amendment validation (test_runner)
verb_pattern(integrate,  info_processing).   % committed-change recording (registry_hygiene)

% --- Process Control ---
verb_pattern(activate,   process_control).
verb_pattern(run,        process_control).
verb_pattern(reboot,     process_control).
verb_pattern(expect,     process_control).
verb_pattern(idle,       process_control).

% --- Decision Gate (sub-type of process_control) ---
verb_pattern(confirm,      decision_gate).
verb_pattern(approve,      decision_gate).
verb_pattern(authorize,    decision_gate).
verb_pattern(authenticate, decision_gate).

% --- Perception ---
verb_pattern(learn,      perception).

% ---------------------------------------------------------------------------
% Movement direction
% ---------------------------------------------------------------------------

%! movement_direction(?PatternAtom:atom, ?Direction:atom) is nondet.
%  Direction ∈ {source, receptor, neutral, source_or_receptor}
movement_direction(generate,     source).
movement_direction(export,       source).
movement_direction(propose,      source).
movement_direction(send,         source).
movement_direction(notify,       source).
movement_direction(deliver,      source).
movement_direction(ship,         source).
movement_direction(transfer,     source).
movement_direction(show,         source).
movement_direction(stream,       source).
movement_direction(offer,        source).
movement_direction(receive,      receptor).
movement_direction(pick_up,      receptor).
movement_direction(install,      receptor).
movement_direction(request,      receptor).
movement_direction(order,        receptor).
movement_direction(import,       receptor).
movement_direction(pay,          receptor).
movement_direction(learn,        receptor).
movement_direction(review,       neutral).
movement_direction(monitor,      neutral).
movement_direction(compare,      neutral).
movement_direction(inspect,      neutral).
movement_direction(record,       neutral).
movement_direction(store,        neutral).
movement_direction(modify,       neutral).
movement_direction(select,       neutral).
movement_direction(connect,      neutral).
movement_direction(has,          neutral).
movement_direction(activate,     neutral).
movement_direction(run,          neutral).
movement_direction(reboot,       neutral).
movement_direction(expect,       neutral).
movement_direction(idle,         neutral).
movement_direction(confirm,      neutral).
movement_direction(approve,      neutral).
movement_direction(authorize,    neutral).
movement_direction(authenticate, neutral).

% ---------------------------------------------------------------------------
% Synonyms  (surface verb → pattern atom)
% ---------------------------------------------------------------------------

%! synonym(?PatternAtom:atom, ?SurfaceVerb:atom) is nondet.
%  All surface verb atoms that this pattern code subsumes.
synonym(generate,     create).
synonym(generate,     define).
synonym(generate,     generate).
synonym(generate,     're-create').
synonym(generate,     recreate).
synonym(export,       export).
synonym(export,       duplicate).
synonym(propose,      propose).
synonym(propose,      declare).
synonym(send,         send).
synonym(send,         notify).
synonym(send,         acknowledge).
synonym(send,         explain).
synonym(deliver,      deliver).
synonym(deliver,      give).
synonym(deliver,      bring).
synonym(ship,         ship).
synonym(transfer,     transfer).
synonym(transfer,     place).
synonym(show,         show).
synonym(stream,       stream).
synonym(offer,        offer).
synonym(receive,      receive).
synonym(receive,      clarify).
synonym(receive,      acquire).
synonym(pick_up,      pick_up).
synonym(pick_up,      take).
synonym(pick_up,      get).
synonym(install,      install).
synonym(request,      request).
synonym(order,        order).
synonym(import,       import).
synonym(pay,          pay).
synonym(review,       review).
synonym(monitor,      monitor).
synonym(compare,      compare).
synonym(inspect,      inspect).
synonym(record,       record).
synonym(store,        store).
synonym(modify,       simplify).
synonym(modify,       modify).
synonym(select,       select).
synonym(select,       choose).
synonym(connect,      connect).
synonym(connect,      link).
synonym(connect,      associate).
synonym(has,          has).
synonym(activate,     activate).
synonym(run,          run).
synonym(reboot,       reboot).
synonym(expect,       expect).
synonym(expect,       'prepare for').
synonym(idle,         idle).
synonym(confirm,      confirm).
synonym(approve,      approve).
synonym(authorize,    authorize).
synonym(authorize,    'authorize').
synonym(authenticate, authenticate).
synonym(learn,        learn).

% ---------------------------------------------------------------------------
% Agent memory update rules
% ---------------------------------------------------------------------------

%! agent_memory_rule(?Fundamental:atom, ?UpdatesKnows:bool, ?UpdatesHas:bool) is nondet.
%  Specifies which state tables the engine updates after a step of this type.
%  UpdatesKnows: true → add to actor's 'knows' table after execution
%  UpdatesHas:   true → update actor's 'has' table (source loses, receptor gains)
%                       only in a physical local context; informational contexts
%                       always leave 'has' unchanged regardless of this flag.
agent_memory_rule(creation,       true,  true).
agent_memory_rule(destruction,    true,  true).
agent_memory_rule(movement,       true,  true).
agent_memory_rule(info_processing,true,  false).
agent_memory_rule(process_control,false, false).
agent_memory_rule(decision_gate,  false, false).  % updates disposition_state instead
agent_memory_rule(perception,     true,  false).

% ---------------------------------------------------------------------------
% Decision gate modes
% ---------------------------------------------------------------------------

%! decision_gate_mode(?PatternAtom:atom, ?Mode:atom) is nondet.
%  Mode ∈ {object_directed, action_directed}
%  object_directed  — evaluates a domain object; produces a disposition state
%  action_directed  — evaluates a planned step; modifies the process plan structure
decision_gate_mode(confirm,      object_directed).
decision_gate_mode(approve,      object_directed).
decision_gate_mode(authorize,    object_directed).
decision_gate_mode(authenticate, object_directed).

% Action-directed gate verbs (not yet in patterns.pl; recorded here as spec)
decision_gate_mode(cancel,       action_directed).
decision_gate_mode(postpone,     action_directed).
decision_gate_mode(escalate,     action_directed).
decision_gate_mode(skip,         action_directed).
decision_gate_mode(defer,        action_directed).

% ---------------------------------------------------------------------------
% Disposition states (object-directed decision gate outcomes)
% ---------------------------------------------------------------------------

%! disposition_state(?State:atom) is nondet.
disposition_state(pending).
disposition_state(approved).
disposition_state(rejected).
disposition_state(blocked).

% ---------------------------------------------------------------------------
% Result types
% ---------------------------------------------------------------------------

%! result_type(?PatternAtom:atom, ?Type:atom) is nondet.
%  Type ∈ {entity_state_change, disposition_state, plan_modification}
result_type(confirm,      disposition_state).
result_type(approve,      disposition_state).
result_type(authorize,    disposition_state).
result_type(authenticate, disposition_state).
result_type(cancel,       plan_modification).
result_type(postpone,     plan_modification).
result_type(escalate,     plan_modification).
result_type(skip,         plan_modification).
result_type(defer,        plan_modification).

%  All other patterns default to entity_state_change.
result_type(P, entity_state_change) :-
    verb_pattern(P, F),
    \+ memberchk(F, [decision_gate]),
    \+ result_type(P, disposition_state),
    \+ result_type(P, plan_modification).

% ---------------------------------------------------------------------------
% Agent class taxonomy
% ---------------------------------------------------------------------------

%! agent_class_type(?Class:atom) is nondet.
agent_class_type(individual_person).
agent_class_type(organization).
agent_class_type(system_component).
agent_class_type(artifact).
agent_class_type(unspecified_agent).

%! artifact_class(?Class:atom) is det.
%  Confirms that artifact is the one class excluded from the Actor slot.
artifact_class(artifact).

% ---------------------------------------------------------------------------
% Convenience semi-deterministic classification helpers
% ---------------------------------------------------------------------------

%! is_source_movement(+P:atom) is semidet.
is_source_movement(P) :-
    verb_pattern(P, movement),
    movement_direction(P, source).

%! is_receptor_movement(+P:atom) is semidet.
is_receptor_movement(P) :-
    verb_pattern(P, movement),
    movement_direction(P, receptor).

%! is_process_control(+P:atom) is semidet.
is_process_control(P) :-
    verb_pattern(P, F),
    memberchk(F, [process_control, decision_gate]).

%! is_decision_gate(+P:atom) is semidet.
is_decision_gate(P) :-
    verb_pattern(P, decision_gate).

%! is_creation(+P:atom) is semidet.
is_creation(P) :- verb_pattern(P, creation).

%! is_perception(+P:atom) is semidet.
is_perception(P) :- verb_pattern(P, perception).

%! is_info_processing(+P:atom) is semidet.
is_info_processing(P) :- verb_pattern(P, info_processing).
