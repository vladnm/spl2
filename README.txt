REPRODUCIBLE DEMO
=================
"Self-Maintenance as a Consequence of Hierarchical Semantic Constraint"
Companion artifact for the SelfMaintenance manuscript.

This repository is a self-contained, minimal extract of the SEMPL system,
trimmed to exactly the files required to run the self-maintenance demonstration
described in the paper. It reproduces Claims 1-3 and Figure 1.

----------------------------------------------------------------------
WHAT THE DEMO DEMONSTRATES
----------------------------------------------------------------------

The engine recovers, narrates, and stress-tests its OWN governed
self-maintenance process (the `engine_maintenance` self-model) and prints a
deterministic, machine-checked transcript. Three claims are each asserted with
an explicit PASS/FAIL verdict:

  CLAIM 1  Recovery     — the human approval gate (approve -> commit) is
                          RECOVERED as an ordering constraint, not merely
                          declared: approve(em4) precedes commit(em6) in the
                          repaired order even when the spec is shuffled.

  CLAIM 2  Narration    — the engine explains WHY commit is placed where it is,
                          using a faithful projection of the SAME constraint
                          families that produced the order. The stated basis,
                          gate_requires_approval_before_use(proposed_amendment),
                          is the very workflow_gate edge the recovery engine
                          used: the explanation IS the mechanism.

  CLAIM 3  Faithfulness — a counterfactual proves the coupling. Removing the
                          approve step provably deletes the "commit requires
                          approval" justification AND changes the recovered
                          order together — not a post-hoc narrative.

On success the script exits 0 (so it doubles as a regression check) and writes
the before/after governance figure used as Figure 1 in the paper. The script
asserts nothing into the live ontology.

----------------------------------------------------------------------
REQUIREMENTS
----------------------------------------------------------------------

  SWI-Prolog 9.x   (https://www.swi-prolog.org/Download.html)
  graphviz "dot"   (optional; only needed to render the PNG figure — the DOT
                    source is written regardless, and the three claims do not
                    depend on it)

No additional packages or libraries are required.

----------------------------------------------------------------------
HOW TO RUN
----------------------------------------------------------------------

From the repository root:

  $ swipl scripts/demo_self_maintenance.pl

The transcript prints to standard output and ends with:

  RESULT: ALL CLAIMS DEMONSTRATED -- self-maintenance is faithful by construction.

The figure is written to:

  docs/demo_self_maintenance.dot   (always)
  docs/demo_self_maintenance.png   (when graphviz "dot" is installed)

If "dot" is not on your PATH, render the figure manually:

  $ dot -Tpng docs/demo_self_maintenance.dot -o docs/demo_self_maintenance.png

----------------------------------------------------------------------
REPOSITORY LAYOUT
----------------------------------------------------------------------

  scripts/demo_self_maintenance.pl
      The demonstration entry point (run this).

  src/
      The inference engine and supporting modules:
        process_model.pl            core repair/ordering engine
        knowledge_gap_core.pl       knowledge-state + gap rules (included by
                                    process_model.pl)
        explain.pl                  read-only "why"/counterfactual layer
                                    (faithfulness by construction)
        process_library_registry.pl auto-discovery of process self-models
        process_ontology.pl         process-level ontology helpers
        natural_language_parser.pl  CNL surface parsing helpers
        process_visualizer.pl       session/figure rendering
        session_logger.pl           session bookkeeping
        dot_review.pl               DOT read-back checks

  data/
      The Level 2/Level 3 ontology the engine is constrained by:
        patterns.pl                 universal verb-pattern registry (Level 3)
        cnl_ontology.pl             constrained-natural-language ontology
        transition_signatures.pl    canonical transition encodings
        agent_classes.pl            actor classification
        object_ontology.pl          object part/whole relations
        location_ontology.pl        location relations
        time_ontology.pl            temporal relations

  process_library/engine_maintenance/engine_maintenance.pl
      The engine_maintenance self-model: the engine's own governed
      maintenance loop (em1 detect -> em2 propose -> em3 review ->
      em4 approve [HUMAN GATE] -> em5 test -> em6 commit -> em7 integrate),
      expressed as a process the engine can read about itself.

  docs/
      Output directory for the generated figure.

----------------------------------------------------------------------
NOTES
----------------------------------------------------------------------

- This is a minimal extract. The full SEMPL system (all self-models, the
  additional demonstration and benchmark scripts, and the test suite) lives in
  the complete project repository; only the closure needed to run this single
  demonstration is included here.

- The transcript is deterministic: repeated runs produce byte-identical output.
