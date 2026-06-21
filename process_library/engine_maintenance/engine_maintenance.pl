:- module(process_library_engine_maintenance, [
    process_metadata/2,
    process_goal/1,
    process_entity/2,
    process_entity_context/2,
    normalized_step/7,
    normalized_actions/1
]).

% ===========================================================================
% engine_maintenance.pl — SEMPL models its OWN self-maintenance loop as a process
% ===========================================================================
% This is the Layer-B self-model (§4 Phase 3 of docs/self_maintenance_plan.md):
% the governed, human-in-the-loop lifecycle by which the engine proposes,
% reviews, and (only after approval) commits amendments to its own ontology —
% expressed as a normalized SEMPL process so the engine can order/repair a
% description of how it maintains itself.
%
% The governed loop (detect -> propose -> review -> APPROVE (human gate) ->
% test -> commit -> integrate) is modelled as a chain of informational objects:
%
%   spec_gap -> proposed_amendment -> review_decision
%            -> [approve proposed_amendment]                (the human gate)
%            -> test_result
%            -> [commit proposed_amendment into ontology_file]  (gated consumer)
%            -> committed_change
%
% WORKFLOW-GATE EXERCISE (§4 Phase 3): em4 `approve` on proposed_amendment sets
% a decision_gate (apr => approved); em6 `commit` (transfer/plc) re-touches the
% SAME proposed_amendment with a post-gate, access-requiring pattern. Under
% shuffle this forces the engine's workflow-gate machinery
% (gated_objects/2, check_workflow_gate_seq/7, build_workflow_gate_edges) to
% recover "approve must precede commit" — the human review gate cannot be
% bypassed. This is the self-referential closure: the engine's own governance
% rule (no commit without human approval) is enforced by the engine's own
% gate recovery.
%
% NOTE — every object here is `informational`: self-maintenance is a purely
% informational/governance process. Like engine_execution this is a falsifiable
% claim the context-alignment audit (src/context_alignment_audit.pl) can check
% against the runtime-derived context (cf. §2c of the self-maintenance plan).
%
% PATTERN-COVERAGE FLAG (§4 Phase 3 / Phase 5 hardening — RESOLVED for producers):
% several genuine maintenance operations originally had NO dedicated verb pattern
% in data/patterns.pl and were folded onto `generate`. Phase 5 (F2) added
% dedicated verbs for the four that materialise a NEW informational artifact, so
% they now carry their own surface word while preserving the original
% object-lifecycle (creation) behaviour:
%   - gap *detect*    (em1) -> `detect`    (info_processing; lifecycle creation,
%                                           produces spec_gap)
%   - amendment *propose* (em2) -> `propose` (creation fundamental; the pps()
%                                           code now has a pattern_atom/2 mapping,
%                                           produces proposed_amendment)
%   - amendment *test*  (em5) -> `test`     (info_processing; lifecycle creation,
%                                           produces test_result)
%   - change *integrate* (em7) -> `integrate` (info_processing; lifecycle creation,
%                                           produces committed_change)
% em3 *review* DELIBERATELY stays `generate`: `review` is an evaluate/USE verb
% shared by six corpus domains (it consumes an existing object), so it cannot
% itself PRODUCE the review_decision artifact without corrupting its meaning
% everywhere else. This residual is itself the Layer-B analogue of Finding F2:
% "produce a decision by reviewing" has no producer verb, and overloading
% `review` would be a per-domain hack — so the honest model keeps `generate`.
% Only `approve` (em4, the gate) and `transfer` (em6, the gated commit) were
% already first-class, ordering-relevant patterns.
%
% EXPECTED (LEGITIMATE) BRIDGES: ordering the natural sequence yields a perfect
% em1..em7 order with TWO correctly-inferred `send` bridges, NOT phantom bridges:
%   - send proposed_amendment (amendment_proposer -> reviewer) before em4 approve
%   - send proposed_amendment (reviewer -> registry_hygiene) before em6 commit
% proposed_amendment is touched by three actors (proposer, reviewer, registry)
% but the loop omits the mechanical hand-offs; the engine's object-access gap
% detection correctly supplies them. This is a positive self-model result and a
% clean contrast with engine_execution (pure dataflow, 0 bridges).
% ===========================================================================

:- use_module('../../src/process_model').
:- use_module('../../src/process_visualizer').
:- use_module('../../src/session_logger').

process_metadata(domain, engine_maintenance).
process_metadata(session, engine_maintenance).
process_metadata(title, 'SEMPL self-maintenance loop modelled as a process (self-model, Layer B)').
process_metadata(primary_format, prolog).
process_metadata(optional_export, ttl).

process_goal('Model the engine''s own governed self-maintenance loop as an informational process: detect a spec gap, propose an ontology amendment, have a human reviewer review and approve it (the non-bypassable gate), test the approved amendment, then commit and integrate the committed change.').

% Terminal state: registry_hygiene produces the committed change — the
% right-boundary ordering anchor for the maintenance loop.
process_model:process_goal(engine_maintenance, agent(registry_hygiene), object(committed_change), state('committed_change:generated')).

% em1 (detect spec_gap) is the canonical first step of the maintenance loop.
process_model:process_start_step(engine_maintenance, em1).

% ---------------------------------------------------------------------------
% Object sequence declarations — cross-chain dataflow ordering
% object_sequence(A, before, B): every step operating on object A must precede
% every step operating on object B in the engine_maintenance domain.
% ---------------------------------------------------------------------------

% A spec gap is detected before any amendment can be proposed for it.
process_model:object_sequence(spec_gap,            before, proposed_amendment,
    dataflow_dependency(detect_before_propose)).

% Tests must pass before the change is integrated into the ontology.
process_model:object_sequence(test_result,         before, committed_change,
    dataflow_dependency(test_before_commit)).

% The amendment is the source of the committed change.
process_model:object_sequence(proposed_amendment,  before, committed_change,
    dataflow_dependency(amendment_before_change)).

% NOTE — review_decision and test_result deliberately use process_step_precedes
% (below) rather than object_sequence. proposed_amendment is touched at THREE
% lifecycle stages (propose em2, approve em4, commit em6); a coarse
% object_sequence(proposed_amendment, before, review_decision) would force the
% single review step AFTER approve and commit (all-before-all semantics),
% inverting the loop. Precise step-pair edges avoid that over-constraint.

% ---------------------------------------------------------------------------
% Same-object lifecycle / gate-ordering constraints (process_step_precedes/4).
% These cannot be expressed by object_sequence because the steps either share
% an object, or one object is single-stage while proposed_amendment is
% multi-stage (see NOTE above), or they encode the human-review gate directly.
% ---------------------------------------------------------------------------

% The amendment is created before the reviewer forms a decision on it.
process_model:process_step_precedes(engine_maintenance, em2, em3,
    lifecycle(propose_before_review)).

% proposed_amendment lifecycle: proposed -> approved -> committed.
process_model:process_step_precedes(engine_maintenance, em2, em4,
    lifecycle(propose_before_approve)).
process_model:process_step_precedes(engine_maintenance, em4, em6,
    gate(approve_before_commit)).

% The human review decision is produced before the reviewer approves.
process_model:process_step_precedes(engine_maintenance, em3, em4,
    gate(review_before_approve)).

% Only an APPROVED amendment is tested, and only a TESTED amendment is committed.
process_model:process_step_precedes(engine_maintenance, em4, em5,
    gate(approve_before_test)).
process_model:process_step_precedes(engine_maintenance, em5, em6,
    lifecycle(test_before_commit)).

% The commit is recorded as a committed change.
process_model:process_step_precedes(engine_maintenance, em6, em7,
    lifecycle(commit_before_integrate)).

% ---------------------------------------------------------------------------
% Entity ontology
% Actors are the engine's maintenance modules (system_component) plus the human
% reviewer; objects are the loop's informational artifacts.
% ---------------------------------------------------------------------------

% --- Actors (agents) ---
process_entity(self_inspect,       system_component).   % spec-gap detection
process_entity(amendment_proposer, system_component).   % candidate-amendment synthesis
process_entity(reviewer,           individual_person).  % human review gate
process_entity(test_runner,        system_component).   % amendment validation
process_entity(registry_hygiene,   system_component).   % commit + integrate

% --- Objects (informational artifacts of the maintenance loop) ---
process_entity(spec_gap,           artifact).
process_entity(proposed_amendment, artifact).
process_entity(review_decision,    artifact).
process_entity(test_result,        artifact).
process_entity(ontology_file,      artifact).
process_entity(committed_change,   artifact).

% --- Context declarations (falsifiable hypotheses; cf. §2c) ---
% Every object in the engine's own maintenance loop is informational.
process_entity_context(spec_gap,           informational).
process_entity_context(proposed_amendment, informational).
process_entity_context(review_decision,    informational).
process_entity_context(test_result,        informational).
process_entity_context(ontology_file,      informational).
process_entity_context(committed_change,   informational).

% ---------------------------------------------------------------------------
% Normalized steps — the maintenance loop as action/7 rows.
% normalized_step(Id, Pattern, Actor, Tool, Object, at(Holder, Location), Result)
%
% Gate anatomy:
%   em4 approve  -> sets decision_gate state `approved` on proposed_amendment
%   em6 transfer -> re-touches proposed_amendment with a post-gate pattern
%                   (use_requires_object_access) => the gate must already be
%                   approved, so approve necessarily precedes commit.
% ---------------------------------------------------------------------------

normalized_step(em1, detect,   self_inspect,       gap_scanner,          spec_gap,           at(self_inspect,       analysis_stage), 'spec_gap:detected').
normalized_step(em2, propose,  amendment_proposer, proposal_synthesizer, proposed_amendment, at(spec_gap,           proposal_stage), 'proposed_amendment:proposed').
normalized_step(em3, generate, reviewer,           review_console,       review_decision,    at(proposed_amendment, review_stage),   'review_decision:generated').
normalized_step(em4, approve,  reviewer,           approval_console,     proposed_amendment, at(review_decision,    review_stage),   'proposed_amendment:approved').
normalized_step(em5, test,     test_runner,        test_harness,         test_result,        at(proposed_amendment, test_stage),     'test_result:tested').
normalized_step(em6, transfer, registry_hygiene,   ontology_writer,      proposed_amendment, at(ontology_file,      registry_stage), 'proposed_amendment:committed').
normalized_step(em7, integrate, registry_hygiene,  change_recorder,      committed_change,   at(proposed_amendment, registry_stage), 'committed_change:integrated').

normalized_actions(Actions) :-
    findall(action(Id, Pat, Actor, Tool, Obj, Aux, Result),
            normalized_step(Id, Pat, Actor, Tool, Obj, Aux, Result),
            Actions).
