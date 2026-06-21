% explain.pl — read-only explanation / faithfulness-by-construction layer
%
% Phase 6B deliverable (self_maintenance_plan.md §2d "Explainability
% demonstration").  Projects the justification terms the ordering engine
% ALREADY produces into a step-by-step account of why each recovered action is
% positioned where it is, and — for bridges — which gap it fills.  The trace is
% a pure projection of the engine's own constraint families: it asserts nothing
% and re-uses the SAME edge builders that repair_process/2 uses, so the
% explanation IS the mechanism (faithfulness by construction), not a post-hoc
% narrative.
%
% Mirrors the existing report predicates (self_inspect:print_spec_gap_report/0,
% registry_hygiene:print_registry_hygiene_report/1).
%
% Exported predicates:
%   explain_action/3        — +Action, +Context, -Explanation
%   explain_process/2       — +Domain, -Explanations  (runs repair_process/2)
%   why/2                   — alias for explain_process/2
%   print_process_explanation/1 — +Domain, human-readable trace to stdout
%   print_explanation/1     — +Explanation, single-action trace to stdout
%   explain_amendment/2     — +AmendmentId, -Explanation (Phase-4 provenance/3)
%   explain_counterfactual/3 — +Domain, +DropId, -Report (faithfulness probe)
%
% CNL Publication Draft reference: Section 4.12 (Introspection Layer) /
% explainability-as-derivation corollary.

:- module(explain, [
    explain_action/3,
    explain_process/2,
    why/2,
    print_process_explanation/1,
    print_explanation/1,
    explain_amendment/2,
    explain_counterfactual/3
]).

:- use_module(process_library_registry, [process_actions/2]).
:- use_module(process_model, [repair_process/2]).
:- use_module(library(lists)).

% ---------------------------------------------------------------------------
% Constraint families — the SAME builders repair_process/2 consumes.
% Each clause names a family and the engine predicate that produces its edges.
% Listing them here is what makes the explanation faithful: an incoming edge in
% the explanation can only exist because the engine itself derived it.
% ---------------------------------------------------------------------------

%! family_edges(?Family:atom, +Actions:list, -Edges:list) is nondet.
family_edges(object_sequence, Actions, Edges) :-
    process_model:build_object_sequence_edges(Actions, Edges).
family_edges(step_precedes, Actions, Edges) :-
    process_model:build_process_step_precedes_edges(Actions, Edges).
family_edges(workflow_gate, Actions, Edges) :-
    process_model:build_workflow_gate_edges(Actions, Edges).
family_edges(lifecycle, Actions, Edges) :-
    process_model:build_lifecycle_edges(Actions, Edges).
family_edges(subgoal, Actions, Edges) :-
    process_model:build_subgoal_ordering_edges(Actions, Edges).
family_edges(goal_anchor, Actions, Edges) :-
    process_model:build_process_goal_edges(Actions, Edges).

% ---------------------------------------------------------------------------
% Position constraints — incoming ordering edges that place an action after
% its predecessors, attributed to the family that derived them.
% ---------------------------------------------------------------------------

%! position_constraint(+Context:list, +Id, -Constraint) is nondet.
%  True when some Family edge places action Id after PredId within Context.
position_constraint(Context, Id, constraint(Family, PredId, Weight, Basis)) :-
    family_edges(Family, Context, Edges),
    member(edge(PredId, Id, Weight), Edges),
    PredId \== Id,
    constraint_basis(Family, PredId, Id, Context, Basis).

%! constraint_basis(+Family, +PredId, +Id, +Context, -Basis) is det.
%  Surfaces the declarative reason for the edge in the engine's own vocabulary.
constraint_basis(workflow_gate, PredId, _Id, Context, gate_requires_approval_before_use(GateObject)) :-
    action_object(PredId, Context, GateObject), !.
constraint_basis(object_sequence, PredId, Id, Context, object_flow(PredObject, before, Object)) :-
    action_object(PredId, Context, PredObject),
    action_object(Id, Context, Object), !.
constraint_basis(lifecycle, PredId, _Id, Context, creation_precedes_use(PredObject)) :-
    action_object(PredId, Context, PredObject), !.
constraint_basis(step_precedes, _PredId, _Id, _Context, declared_step_precedence) :- !.
constraint_basis(subgoal, _PredId, _Id, _Context, subgoal_prerequisite) :- !.
constraint_basis(goal_anchor, _PredId, _Id, _Context, goal_terminal_anchor) :- !.
constraint_basis(_, _, _, _, derived_constraint).

%! action_object(+Id, +Context, -Object) is semidet.
action_object(Id, Context, Object) :-
    memberchk(action(Id, _, _, _, Object, _, _), Context).

% ---------------------------------------------------------------------------
% Single-action explanation
% ---------------------------------------------------------------------------

%! explain_action(+Action, +Context, -Explanation) is det.
%  Context is context(RecoveredActions, InputIds): the recovered action list and
%  the set of action ids that were present in the original input (so bridges can
%  be distinguished).  Explanation =
%    explanation(Id, Action, position(Index), Role, Constraints)
%  where Role is original | bridge(Pattern, Object, Result) and Constraints is a
%  sorted list of constraint(Family, PredId, Weight, Basis).
explain_action(Action, context(Recovered, InputIds), Explanation) :-
    Action = action(Id, _Pattern, _Actor, _Tool, _Object, _Aux, _Result),
    ( nth0(Index, Recovered, Action) -> true ; Index = -1 ),
    findall(C, position_constraint(Recovered, Id, C), Constraints0),
    sort(Constraints0, Constraints),
    action_role(InputIds, Action, Role),
    Explanation = explanation(Id, Action, position(Index), Role, Constraints).

%! action_role(+InputIds:list, +Action, -Role) is det.
action_role(InputIds, action(Id, _, _, _, _, _, _), original) :-
    memberchk(Id, InputIds), !.
action_role(_InputIds, action(_, Pattern, _, _, Object, _, Result), bridge(Pattern, Object, Result)).

% ---------------------------------------------------------------------------
% Whole-process explanation
% ---------------------------------------------------------------------------

%! explain_process(+Domain:atom, -Explanations:list) is det.
%  Runs the real recovery pipeline (repair_process/2) and explains every action
%  in the recovered order.  Asserts nothing.
explain_process(Domain, Explanations) :-
    process_actions(Domain, Input),
    repair_process(Input, Recovered),
    findall(Id, member(action(Id, _, _, _, _, _, _), Input), InputIds),
    findall(E,
        ( member(Action, Recovered),
          explain_action(Action, context(Recovered, InputIds), E) ),
        Explanations).

%! why(+Domain:atom, -Explanations:list) is det.
%  Conversational alias for explain_process/2.
why(Domain, Explanations) :-
    explain_process(Domain, Explanations).

% ---------------------------------------------------------------------------
% Amendment provenance projection (Phase 4 self-modification is self-explaining)
% ---------------------------------------------------------------------------

%! explain_amendment(?AmendmentId, -Explanation) is nondet.
%  Projects a proposed amendment's provenance/3 into an explanation of why the
%  engine proposed this self-change.  Fails silently if the review queue module
%  is not loaded.
explain_amendment(AmendmentId,
                  amendment_explanation(AmendmentId, Kind, Term,
                                        proposed_because(Source, Evidence, Justification))) :-
    current_predicate(proposed_amendments:proposed_amendment/4),
    proposed_amendments:proposed_amendment(AmendmentId, Kind, Term,
                                           provenance(Source, Evidence, Justification)).

% ---------------------------------------------------------------------------
% Counterfactual faithfulness probe (ties to §4b dropout)
% ---------------------------------------------------------------------------

%! explain_counterfactual(+Domain:atom, +DropId, -Report) is det.
%  Removes DropId from the input, re-runs recovery, and reports BOTH the
%  justifications that disappear AND the change in recovered order — evidence
%  that the explanation tracks the mechanism (when a constraint source is
%  removed, both its dependent explanations and the order change together).
%    Report = counterfactual(DropId, LostConstraints, order(Before), order(After))
explain_counterfactual(Domain, DropId,
                       counterfactual(DropId, LostConstraints, order(Before), order(After))) :-
    explain_process(Domain, FullExplanations),
    findall(lost(Id, Constraint),
        ( member(explanation(Id, _, _, _, Constraints), FullExplanations),
          member(Constraint, Constraints),
          Constraint = constraint(_, DropId, _, _) ),
        LostConstraints),
    process_actions(Domain, Input),
    exclude(action_has_id(DropId), Input, Reduced),
    repair_process(Input, RecFull),
    repair_process(Reduced, RecReduced),
    recovered_ids(RecFull, Before),
    recovered_ids(RecReduced, After).

%! action_has_id(+DropId, +Action) is semidet.
%  True when Action's identifier is exactly DropId.  Used as the filter for
%  exclude/3.  A named helper (rather than a yall lambda) so the captured
%  DropId is shared, not copied — a copied lambda would leave the comparison
%  variable unbound and silently match nothing.
action_has_id(DropId, action(Id, _, _, _, _, _, _)) :- Id == DropId.

%! recovered_ids(+Actions:list, -Ids:list) is det.
recovered_ids(Actions, Ids) :-
    findall(Id, member(action(Id, _, _, _, _, _, _), Actions), Ids).

% ---------------------------------------------------------------------------
% Human-readable trace (mirrors print_spec_gap_report/0 style)
% ---------------------------------------------------------------------------

%! print_process_explanation(+Domain:atom) is det.
print_process_explanation(Domain) :-
    explain_process(Domain, Explanations),
    format("--- EXPLANATION: ~w ---~n", [Domain]),
    forall(member(E, Explanations), print_explanation(E)),
    writeln('--- END EXPLANATION ---').

%! print_explanation(+Explanation) is det.
print_explanation(explanation(Id, action(Id, Pattern, Actor, _, Object, _, Result),
                              position(Index), Role, Constraints)) :-
    format("  [~w] ~w  ~w(~w) -> ~w~n", [Index, Id, Pattern, Object, Result]),
    format("        actor: ~w  role: ~w~n", [Actor, Role]),
    ( Constraints == []
    ->  format("        placed by: (no incoming constraints — entry point)~n", [])
    ;   format("        placed after:~n", []),
        forall(member(constraint(Family, PredId, Weight, Basis), Constraints),
               format("          - ~w via ~w (w=~w): ~w~n",
                      [PredId, Family, Weight, Basis]))
    ).
