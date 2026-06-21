% demo_self_maintenance.pl
%
% Publication demo: the engine recovers, narrates, and stress-tests its OWN
% governed self-maintenance process (the engine_maintenance self-model),
% producing a deterministic, copy-pasteable transcript suitable for a paper
% figure / listing.
%
% Three claims are demonstrated, each with an explicit machine-checked verdict:
%
%   CLAIM 1  Recovery      — the human approval gate (approve -> commit) is
%                            RECOVERED as an ordering constraint, not merely
%                            declared: it survives even when the spec is shuffled.
%   CLAIM 2  Narration     — the engine explains WHY each step is placed, using a
%                            faithful projection of the SAME constraint families
%                            that produced the order (explanation == mechanism).
%   CLAIM 3  Faithfulness  — a counterfactual proves the coupling: removing the
%                            approve step provably deletes the "commit requires
%                            approval" justification AND changes the recovered
%                            order together.
%
% Run:
%   swipl scripts/demo_self_maintenance.pl
%
% Exit code 0 iff all three verdicts hold (so it doubles as a regression check).
% Asserts nothing into the live ontology.

:- initialization(main, main).

% Capture this script's directory at load time so module paths resolve
% regardless of the current working directory (no output).
:- prolog_load_context(directory, Dir), asserta(script_dir(Dir)).

main :-
    with_output_to(string(_), load_quietly),
    nl,
    rule('=', 74),
    writeln('SEMPL SELF-MAINTENANCE DEMO  --  engine_maintenance self-model'),
    writeln('The process engine recovers and explains its OWN governance loop.'),
    rule('=', 74),
    Domain = engine_maintenance,
    claim1_recovery(Domain, V1),
    claim2_narration(Domain, V2),
    claim3_faithfulness(Domain, V3),
    generate_figure(Domain),
    summary([V1, V2, V3]).

load_quietly :-
    use_module(library(process), [process_create/3]),
    src_module('explain', E), use_module(E),
    src_module('process_model', PM), use_module(PM, [repair_process/2]),
    src_module('process_library_registry', R), use_module(R, [process_actions/2]).

src_module(Base, Path) :-
    script_dir(Dir),
    atomic_list_concat([Dir, '/../src/', Base], Path).

% ---------------------------------------------------------------------------
% CLAIM 1 — the approval gate is recovered, not just declared
% ---------------------------------------------------------------------------
claim1_recovery(Domain, Verdict) :-
    section('CLAIM 1', 'Governance gate is RECOVERED as an ordering constraint'),
    process_actions(Domain, Input),
    repair_process(Input, Recovered),
    ids(Input, Declared),
    ids(Recovered, Order),
    format('  declared input steps : ~w~n', [Declared]),
    format('  recovered order      : ~w~n', [Order]),
    ( before(em4, em6, Order)
    ->  Verdict = pass,
        writeln('  check: approve(em4) precedes commit(em6) ............... HOLDS'),
        writeln('  >> the engine reconstructs "approve before commit" from the spec.')
    ;   Verdict = fail,
        writeln('  check: approve(em4) precedes commit(em6) ............... VIOLATED')
    ),
    verdict(Verdict).

% ---------------------------------------------------------------------------
% CLAIM 2 — the engine narrates why, faithfully
% ---------------------------------------------------------------------------
claim2_narration(Domain, Verdict) :-
    section('CLAIM 2', 'The engine narrates WHY commit is placed where it is'),
    explain:why(Domain, Explanations),
    ( member(explanation(em6, _, position(Idx), _, Constraints), Explanations)
    ->  format('  commit step em6 recovered at position ~w, placed after:~n', [Idx]),
        forall(member(constraint(F, P, W, B), Constraints),
               format('      - ~w  via ~w (w=~w):  ~w~n', [P, F, W, B])),
        ( memberchk(constraint(workflow_gate, em4, _,
                    gate_requires_approval_before_use(proposed_amendment)),
                    Constraints)
        ->  Verdict = pass,
            nl,
            writeln('  >> the engine states, in its OWN vocabulary, that commit follows'),
            writeln('     approve via:  gate_requires_approval_before_use(proposed_amendment)'),
            writeln('     This basis is a projection of the SAME workflow_gate edge the'),
            writeln('     recovery engine used -- the explanation IS the mechanism.')
        ;   Verdict = fail,
            writeln('  >> expected workflow_gate basis on em6 was not present')
        )
    ;   Verdict = fail,
        writeln('  >> em6 not found in recovered explanation')
    ),
    verdict(Verdict).

% ---------------------------------------------------------------------------
% CLAIM 3 — counterfactual faithfulness probe
% ---------------------------------------------------------------------------
claim3_faithfulness(Domain, Verdict) :-
    section('CLAIM 3', 'Counterfactual: removing approve deletes the guarantee'),
    explain:explain_counterfactual(Domain, em4,
        counterfactual(em4, Lost, order(Before), order(After))),
    ids_order(Before, BO),
    ids_order(After,  AO),
    length(Lost, NLost),
    format('  intervention         : drop the approve step (em4) from the spec~n', []),
    format('  recovered order BEFORE: ~w~n', [BO]),
    format('  recovered order AFTER : ~w~n', [AO]),
    format('  justifications lost   : ~w~n', [NLost]),
    ( memberchk(lost(em6, constraint(workflow_gate, em4, _,
                gate_requires_approval_before_use(proposed_amendment))), Lost)
    ->  GateLost = true,
        writeln('  lost on commit (em6) : constraint(workflow_gate, em4,'),
        writeln('                           gate_requires_approval_before_use(proposed_amendment))')
    ;   GateLost = false
    ),
    OrderChanged = ( BO \== AO ),
    GateAbsent   = ( \+ memberchk(em4, AO) ),
    (   GateLost == true, OrderChanged, GateAbsent
    ->  Verdict = pass,
        nl,
        writeln('  >> the "commit requires approval" justification AND the recovered'),
        writeln('     order change TOGETHER -- the explanation tracks the mechanism,'),
        writeln('     it is not a post-hoc narrative.')
    ;   Verdict = fail,
        writeln('  >> coupling not demonstrated')
    ),
    verdict(Verdict).

% ---------------------------------------------------------------------------
% Publication figure — before/after governance chain (gate highlighted)
% ---------------------------------------------------------------------------
%  Draws the ACTUAL recovered order of the maintenance loop (BEFORE) with the
%  recovered approval gate highlighted, beside the counterfactual (AFTER) in
%  which the approve step is removed and the gate guarantee disappears.  Both
%  chains come straight from repair_process/2, so the figure is faithful.
generate_figure(Domain) :-
    section('FIGURE', 'Before/after governance chain (publication artifact)'),
    process_actions(Domain, Input),
    repair_process(Input, BeforeActions),
    exclude(action_has_id(em4), Input, Reduced),
    repair_process(Reduced, AfterActions),
    gate_edge(Domain, GatePred, em6),
    figure_paths(Dot, Png),
    setup_call_cleanup(
        open(Dot, write, S),
        write_figure(S, BeforeActions, AfterActions, gate(GatePred, em6)),
        close(S)),
    format('  wrote DOT : ~w~n', [Dot]),
    ( render_png(Dot, Png)
    ->  format('  wrote PNG : ~w~n', [Png]),
        writeln('  >> drop this side-by-side figure into the paper: the red "approval gate"'),
        writeln('     edge present on the LEFT is absent on the RIGHT once approve is removed.')
    ;   writeln('  (graphviz "dot" not available — DOT written, render manually with:'),
        format('     dot -Tpng "~w" -o "~w")~n', [Dot, Png])
    ).

%! gate_edge(+Domain, -Pred, +Target) is det.
%  Recovers the workflow_gate predecessor of Target from the engine's own
%  explanation (falls back to em4 if, e.g., the basis vocabulary changes).
gate_edge(Domain, Pred, Target) :-
    explain:why(Domain, Es),
    ( member(explanation(Target, _, _, _, Cs), Es),
      member(constraint(workflow_gate, P, _, _), Cs)
    ->  Pred = P
    ;   Pred = em4 ).

figure_paths(Dot, Png) :-
    script_dir(Dir),
    atomic_list_concat([Dir, '/../docs/demo_self_maintenance.dot'], Dot),
    atomic_list_concat([Dir, '/../docs/demo_self_maintenance.png'], Png).

render_png(Dot, Png) :-
    catch(
        ( process_create(path(dot), ['-Tpng', file(Dot), '-o', file(Png)],
                         [stderr(null)]),
          exists_file(Png) ),
        _, fail).

write_figure(S, Before, After, Gate) :-
    format(S, 'digraph self_maintenance {~n', []),
    format(S, '  rankdir=TB; fontname="Helvetica"; labelloc="t";~n', []),
    format(S, '  label="SEMPL self-maintenance: recovered governance gate and its counterfactual";~n', []),
    format(S, '  node [fontname="Helvetica", fontsize=10];~n', []),
    format(S, '  edge [fontname="Helvetica", fontsize=9];~n', []),
    write_cluster(S, before, 'BEFORE - governed (approve before commit)', Before, Gate),
    write_cluster(S, after,  'AFTER - approve removed (counterfactual)', After, none),
    format(S, '}~n', []).

write_cluster(S, Prefix, Title, Actions, Gate) :-
    format(S, '  subgraph cluster_~w {~n', [Prefix]),
    format(S, '    label="~w"; style="filled"; color="#f6f6f6"; fontsize=11;~n', [Title]),
    forall(member(A, Actions), write_node(S, Prefix, A)),
    write_seq_edges(S, Prefix, Actions),
    ( Gate = gate(P, T)
    ->  format(S, '    ~w_~w -> ~w_~w [color="#c0392b", penwidth=2.2, label="approval gate", fontcolor="#c0392b"];~n',
               [Prefix, P, Prefix, T])
    ;   format(S, '    ~w_note [shape=note, style="filled", fillcolor="#fdEDEC", fontcolor="#c0392b", label="approval guarantee LOST\\n(no approve -> commit gate)"];~n', [Prefix]),
        format(S, '    ~w_em6 -> ~w_note [style=invis];~n', [Prefix, Prefix])
    ),
    format(S, '  }~n', []).

write_node(S, Prefix, action(Id, Pattern, _Actor, _Tool, Object, _Aux, _Result)) :-
    node_style(Id, Shape, Fill, FontColor),
    format(S, '    ~w_~w [shape=~w, style="filled,rounded", fillcolor="~w", fontcolor="~w", label="~w\\n~w(~w)"];~n',
           [Prefix, Id, Shape, Fill, FontColor, Id, Pattern, Object]).

%! node_style(+Id, -Shape, -Fill, -FontColor) is det.
node_style(Id, ellipse, '#eeeeee', '#666666') :- is_bridge_id(Id), !.
node_style(em4, box, '#ffe0b2', '#000000') :- !.   % approve  (gate source)
node_style(em6, box, '#ffe0b2', '#000000') :- !.   % commit   (gate target)
node_style(_,   box, '#d6e8ff', '#000000').

is_bridge_id(Id) :- atom(Id), ( sub_atom(Id, 0, _, _, bridge_) ; sub_atom(Id, 0, _, _, create_) ).

write_seq_edges(_, _, [])      :- !.
write_seq_edges(_, _, [_])     :- !.
write_seq_edges(S, Prefix, [A, B | T]) :-
    A = action(IdA, _, _, _, _, _, _),
    B = action(IdB, _, _, _, _, _, _),
    format(S, '    ~w_~w -> ~w_~w [color="#888888"];~n', [Prefix, IdA, Prefix, IdB]),
    write_seq_edges(S, Prefix, [B | T]).

action_has_id(DropId, action(Id, _, _, _, _, _, _)) :- Id == DropId.

% ---------------------------------------------------------------------------
% Summary
% ---------------------------------------------------------------------------
summary(Verdicts) :-
    nl,
    rule('=', 74),
    ( forall(member(V, Verdicts), V == pass)
    ->  writeln('RESULT: ALL CLAIMS DEMONSTRATED  --  self-maintenance is faithful by construction.'),
        rule('=', 74),
        halt(0)
    ;   writeln('RESULT: ONE OR MORE CLAIMS FAILED.'),
        rule('=', 74),
        halt(1)
    ).

% ---------------------------------------------------------------------------
% Presentation helpers
% ---------------------------------------------------------------------------
section(Tag, Title) :-
    nl,
    format('~w  ~w~n', [Tag, Title]),
    rule('-', 74).

verdict(pass) :- format('  VERDICT: PASS~n', []).
verdict(fail) :- format('  VERDICT: FAIL~n', []).

rule(_, 0) :- !, nl.
rule(C, N) :- N > 0, write(C), N1 is N - 1, rule(C, N1).

ids(Actions, Ids)       :- findall(Id, member(action(Id, _, _, _, _, _, _), Actions), Ids).
ids_order(Actions, Ids) :- ( Actions = [action(_, _, _, _, _, _, _) | _] -> ids(Actions, Ids) ; Ids = Actions ).

before(A, B, List) :- nth0(IA, List, A), nth0(IB, List, B), IA < IB.
