% knowledge_gap_core.pl
%
% Extracted from process_model.pl (Phase 6A item 5).
% This file intentionally has no module declaration and is included into the
% process_model module via :- include('./knowledge_gap_core.pl').

%! kstate_lookup(+Actor:atom, +States:list, -KnownList:list) is det.
%  Returns KnownList for Actor in States, or [] if Actor not yet present.
kstate_lookup(Actor, States, Known) :-
    ( member(actor_state(Actor, Known), States) -> true ; Known = [] ).

%! kstate_knows(+Actor:atom, +Object:atom, +States:list) is semidet.
%  True if Actor knows Object in States (base object name matched).
%  Also accepts token-subset matches (min 4 chars): "version" is known when
%  actor knows "all_versions"; "one_version" is known when actor knows "version".
kstate_knows(Actor, Object, States) :-
    kstate_lookup(Actor, States, Known),
    member(knowledge(KObj, _), Known),
    extract_base_object_name(KObj,  BaseK),
    extract_base_object_name(Object, BaseO),
    ( BaseK == BaseO
    ; atom_length(BaseO, LO), LO >= 4, sub_atom(BaseK, _, _, _, BaseO)
    ; atom_length(BaseK, LK), LK >= 4, sub_atom(BaseO, _, _, _, BaseK)
    ).

%! kstate_who_knows(+Object:atom, +States:list, -Holder:atom) is nondet.
%  Enumerates every Actor who currently knows Object.
kstate_who_knows(Object, States, Holder) :-
    member(actor_state(Holder, Known), States),
    member(knowledge(KObj, _), Known),
    extract_base_object_name(KObj,  BaseK),
    extract_base_object_name(Object, BaseO),
    BaseK == BaseO.

%! kstate_add(+Actor:atom, +Object:atom, +StepId:atom, +Pattern:atom,
%!            +SourceActor:atom, +StatesIn:list, -StatesOut:list) is det.
%  Adds knowledge(Object, source(StepId,Pattern,SourceActor)) to Actor's list.
kstate_add(_Actor, Object, _, _, _, States, States) :-
    ( Object = '' ; Object = 'unspecified' ), !.
kstate_add(Actor, Object, StepId, Pat, Src, StatesIn, StatesOut) :-
    extract_base_object_name(Object, BaseObj),
    New = knowledge(BaseObj, source(StepId, Pat, Src)),
    ( select(actor_state(Actor, Existing), StatesIn, Rest) ->
        ( member(knowledge(BaseObj, _), Existing) ->
            StatesOut = StatesIn          % already known - no duplicate
        ;
            StatesOut = [actor_state(Actor, [New|Existing])|Rest]
        )
    ;   StatesOut = [actor_state(Actor, [New])|StatesIn]
    ).

%! apply_action_to_knowledge(+Action:compound, +StatesIn:list,
%!                           -StatesOut:list, -Gaps:list) is det.
%  Given knowledge states before the action:
%    1. Checks whether the Actor knows the Object they need (gap if not).
%    2. Updates states after the action based on pattern semantics.
apply_action_to_knowledge(action(Id, Pat, Actor, _Tool, Object, AuxObject, Result),
                          StatesIn, StatesOut, Gaps) :-
    extract_base_object_name(Object, BaseObj),
    extract_object_from_result(Result, ResObjRaw),
    extract_base_object_name(ResObjRaw, ResObj),

    % ---- pre-condition check ----
    ( ( BaseObj = '' ; BaseObj = 'unspecified' ; Actor == BaseObj ) ->
        Gaps = []                          % nothing to check
    ; Actor = external_agent ->
        Gaps = []                          % external_agent always has access - no gap needed
    ; intake_pattern(Pat) ->
        Gaps = []                          % intake steps acquire - no pre-check
    ; lifecycle_stage(Pat, creation) ->
        Gaps = []                          % creation steps produce the object - no prior knowledge needed
    ; kstate_knows(Actor, BaseObj, StatesIn) ->
        Gaps = []                          % Actor already knows it
    ;
        ( kstate_who_knows(BaseObj, StatesIn, Holder), Holder \= Actor ->
            infer_delivery_bridge(BaseObj, Holder, Actor, Bridge),
            Gaps = [access_gap(Id, Actor, BaseObj, held_by(Holder), Bridge)]
        ;
            % Nobody knows it yet - first appearance in the process
            infer_creation_pattern(BaseObj, Pat, Suggested),
            Gaps = [existence_gap(Id, BaseObj, Suggested, no_prior_creation_action)]
        )
    ),

    % ---- post-condition: update knowledge ----
    % Creator gains the Object they produced
    ( lifecycle_stage(Pat, creation), BaseObj \= '' ->
        kstate_add(Actor, BaseObj, Id, Pat, Actor, StatesIn, S1)
    ;   S1 = StatesIn
    ),
    % Delivery: AuxObject (recipient) gains Object
    ( delivery_pattern(Pat),
      AuxObject \= '', AuxObject \= 'unspecified',
      BaseObj \= '' ->
        kstate_add(AuxObject, BaseObj, Id, Pat, Actor, S1, S2)
    ;   S2 = S1
    ),
    % Intake: Actor gains Object from whoever held it (or world)
    ( intake_pattern(Pat), BaseObj \= '' ->
        ( kstate_who_knows(BaseObj, StatesIn, Giver) ->
            kstate_add(Actor, BaseObj, Id, Pat, Giver, S2, S3)
        ;
            kstate_add(Actor, BaseObj, Id, Pat, world, S2, S3)
        )
    ;   S3 = S2
    ),
    % Actor always gains knowledge of the Result they produced
    ( ResObj \= '' ->
        kstate_add(Actor, ResObj, Id, Pat, Actor, S3, StatesOut)
    ;   StatesOut = S3
    ).

%! build_knowledge_trace(+Actions:list, -Trace:list) is det.
%  Processes actions in the provided order, building a step-by-step trace.
%  Returns list of step_trace(StepId, pre(States), post(States), gaps(Gaps)).
%
%  Two gap sources are merged per step: the linear knowledge-chain check
%  (apply_action_to_knowledge/4, which examines the Object slot) and the
%  sequence/goal provenance checks driven by declared ordering ontology.
build_knowledge_trace(Actions, Trace) :-
    produced_object_set(Actions, Produced),
    actor_set(Actions, Actors),
    build_trace_acc(Actions, Produced, Actors, [], Trace).

build_trace_acc([], _, _, _, []).
build_trace_acc([Action|Rest], Produced, Actors, StatesBefore, [Entry|Trace]) :-
    Action = action(Id, _, _, _, Object, _, _),
    apply_action_to_knowledge(Action, StatesBefore, StatesAfter, ChainGaps),
    sequence_provenance_gaps(Id, Object, Produced, Actors, SeqGaps),
    ( Rest == [] -> goal_provenance_gaps(Id, Produced, Actors, GoalGaps)
    ; GoalGaps = [] ),
    append(ChainGaps, SeqGaps, G1),
    append(G1, GoalGaps, Gaps),
    Entry = step_trace(Id, pre(StatesBefore), post(StatesAfter), gaps(Gaps)),
    build_trace_acc(Rest, Produced, Actors, StatesAfter, Trace).

%! produced_object_set(+Actions:list, -Produced:list) is det.
%  Every base object name that appears as an Object (5th arg) or Result (7th
%  arg) of some action - i.e. every object the input actually produces or
%  operates on directly.
produced_object_set(Actions, Produced) :-
    findall(O,
            ( member(action(_, _, _, _, Obj, _, Res), Actions),
              ( extract_base_object_name(Obj, O)
              ; extract_object_from_result(Res, RO),
                extract_base_object_name(RO, O)
              ),
              O \= '', O \= 'unspecified'
            ),
            Os),
    sort(Os, Produced).

%! actor_set(+Actions:list, -Actors:list) is det.
%  Every atom that acts as an Actor (3rd arg) anywhere in the input.
actor_set(Actions, Actors) :-
    findall(A,
            ( member(action(_, _, A, _, _, _, _), Actions),
              atom(A), A \= '', A \= 'unspecified'
            ),
            As),
    sort(As, Actors).

%! sequence_provenance_gaps(+Id, +Object, +Produced, +Actors, -Gaps) is det.
%  Ontology-driven existence-gap detection from effective_object_sequence/3.
sequence_provenance_gaps(Id, Object, Produced, Actors, Gaps) :-
    extract_base_object_name(Object, B),
    B \= '', B \= 'unspecified',
    memberchk(B, Produced),
    findall(existence_gap(Id, A, Suggested, missing_sequence_predecessor),
            ( effective_object_sequence(A, before, B),
              atom(A),
              A \= '', A \= 'unspecified', A \= B,
              \+ memberchk(A, Produced),
              \+ memberchk(A, Actors),
              \+ agent_class(A, _),
              \+ location(A, _, _),
              infer_creation_pattern(A, generate, Suggested)
            ),
            Raw),
    sort(Raw, Gaps).

%! goal_provenance_gaps(+Id, +Produced, +Actors, -Gaps) is det.
%  Goal-object existence gap at the terminal step when goal output is absent.
goal_provenance_gaps(Id, Produced, Actors, Gaps) :-
    findall(existence_gap(Id, G, Suggested, missing_goal_object),
            ( process_goal(_, _, object(G), _),
              atom(G),
              G \= '', G \= 'unspecified',
              \+ memberchk(G, Produced),
              \+ memberchk(G, Actors),
              effective_object_sequence(Pred, before, G),
              memberchk(Pred, Produced),
              infer_creation_pattern(G, generate, Suggested)
            ),
            Raw),
    sort(Raw, Gaps).

%! verify_process_knowledge(+Actions:list, -AllGaps:list) is det.
%  Returns all gaps (existence_gap/4 and access_gap/5) detected across
%  the full process using the knowledge trace.
verify_process_knowledge(Actions, AllGaps) :-
    build_knowledge_trace(Actions, Trace),
    findall(Gap,
            (member(step_trace(_, _, _, gaps(Gaps)), Trace),
             member(Gap, Gaps)),
            AllGaps).
