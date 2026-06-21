% transition_signatures.pl — Canonical slot-flow transition signatures
%
% SINGLE SOURCE OF TRUTH for inter-pattern role-slot continuity encodings.
% Used by the process_model and session_logger for analysis and slotflow
% diagram generation.
%
% Format
%   transition_signature(SourcePattern, TargetPattern, Encoding)
%
% Slot abbreviations (ATCOR model)
%   a = Actor         (slot 0)
%   t = Tool          (slot 1)
%   c = Content/Object (slot 2)
%   o = AuxObject     (slot 3)
%   r = Result        (slot 4)
%   0 = no continuation from this slot
%
% Encoding is a compact dash-separated pair list  <src><tgt>
%   Each pair encodes one slot mapping from source to target.
%   Example: "oa-cc-ao-t0-r0" means
%     source.AuxO -> target.Actor    (o -> a)
%     source.Content -> target.Content  (c -> c)
%     source.Actor -> target.AuxO    (a -> o)
%     source.Tool -> nothing          (t -> 0)
%     source.Result -> nothing        (r -> 0)
%
% Slot index mapping for Graphviz record port references
%   :0 = Actor  :1 = Tool  :2 = Content  :3 = AuxObject  :4 = Result
%
% Adding new signatures
%   Add a transition_signature/3 fact plus a transition_slot_map/4 fact
%   if you need exact slot-index connectivity for slotflow diagram generation.

:- module(transition_signatures, [
    transition_signature/3,
    transition_slot_map/4,
    transition_signature_for_actions/3,
    transition_slot_map_for_actions/4,
    all_transition_signatures/1,
    signature_fundamental_pair/3,
    transition_context/4,
    transition_context_count/3
]).

:- discontiguous transition_signature/3.
:- discontiguous transition_slot_map/4.
:- discontiguous legacy_transition_signature/3.
:- discontiguous legacy_transition_slot_map/4.
:- discontiguous signature_fundamental_pair/3.

% ============================================================================
% TRANSITION SIGNATURES
% ============================================================================

%! transition_signature(+From:atom, +To:atom, -Encoding:atom) is nondet.
%  Slot-flow encoding between two causally linked action patterns.

% send(w6) -> receive(w2)
%   snd.AuxO(user)        -> rcv.Actor(user)        : o -> a
%   snd.Content(all_ver.) -> rcv.Content(all_ver.)  : c -> c
%   snd.Actor(microsoft)  -> rcv.AuxO(microsoft)    : a -> o
transition_signature(send,     receive,  'oa-cc-ao-t0-r0').

% LEGACY WINDOWS BENCHMARK SIGNATURES
% Kept for old action-level examples, but excluded from the canonical registry
% because they no longer occur in the current research-process corpus.

% generate(w9) -> learn(w7)
%   gen.AuxO(key_pay.)    -> lrn.AuxO(key_pay.)     : o -> o
%   gen.Content(key_pay.) -> lrn.Content(key_pay.)  : c -> c
%   gen.Actor(microsoft)  -> lrn.AuxO(microsoft)    : a -> o
legacy_transition_signature(generate, learn,    'ao-cc-oo-t0-r0').

% learn(w7) -> pay(w3)
%   lrn.Actor(user)      -> pay.Actor(user)      : a -> a
%   lrn.AuxO(microsoft)  -> pay.AuxO(microsoft)  : o -> o
%   (key_payment is the semantic precondition; key≠key_payment so no c→c)
legacy_transition_signature(learn,    pay,      'aa-t0-c0-oo-r0').

% run(w8) -> install(w5)
%   run.Actor(user)       -> ins.Actor(user)      : a -> a
%   run.Tool(key)         -> ins.Tool(key)         : t -> t
%   run.Content(computer) -> ins.AuxO(computer)   : c -> o  (computer is install destination)
legacy_transition_signature(run,      install,  'aa-tt-co-o0-r0').

% install(w5) -> activate(w4)
%   ins.Actor(key)        -> act.Actor(key)        : a -> a
%   ins.Tool(key)         -> act.Tool(key)         : t -> t
%   ins.Content(one_ver.) -> act.Content(one_ver.) : c -> c
%   ins.AuxO(computer) vs act.AuxO(user): no shared value, no connection
legacy_transition_signature(install,  activate, 'aa-tt-cc-o0-r0').

% transfer(w10) -> simplify(w1)
%   trf.Content(windows_dist)  -> smp.Content(windows_dist) : c -> c
%   trf.AuxO(microsoft)        -> smp.Actor(microsoft)      : o -> a  (recipient becomes actor)
legacy_transition_signature(transfer, simplify, 'a0-t0-cc-oa-r0').

% simplify(w1) -> send(w6)  — packaged distribution is then dispatched
%   smp.Actor(microsoft)   -> snd.Actor(microsoft)   : a -> a
%   smp.Tool(single_dvd)   -> snd.Tool(dvd)          : t -> t
%   smp.Content(win_dist.) -> snd.Content(all_ver.)  : c -> c
legacy_transition_signature(simplify, send,     'aa-tt-cc-o0-r0').

% receive(w2) -> run(w8)  — software received, installation is launched
%   rcv.Actor(user)        -> run.Actor(user)         : a -> a
legacy_transition_signature(receive,  run,      'aa-t0-c0-o0-r0').

% pay(w3) -> run(w8)
%   pay.Actor(user)   -> run.Actor(user)  : a -> a
%   pay.Content(key)  -> run.Tool(key)    : c -> t  (purchased key becomes the run instrument)
legacy_transition_signature(pay,      run,      'aa-t0-ct-o0-r0').

% transfer -> receive  — baseline stock enters the distribution center
transition_signature(transfer, receive,  'oa-cc-ao-t0-r0').

% receive -> monitor  — received stock is then monitored by the holder
transition_signature(receive,  monitor,  'aa-t0-cc-o0-r0').

% monitor -> compare  — monitored stock is compared against threshold
transition_signature(monitor,  compare,  'aa-tt-cc-o0-r0').

% generate -> offer  — generated entitlement is offered downstream
transition_signature(generate, offer,    'aa-t0-cc-o0-r0').

% offer -> learn  — offered entitlement becomes customer knowledge
transition_signature(offer,    learn,    'oa-cc-ao-t0-r0').

% request -> receive  — requested artefact is received by the requested party
transition_signature(request,  receive,  'oa-cc-ao-t0-r0').

% notify -> receive  — notified artefact is received by the notified party
transition_signature(notify,   receive,  'oa-cc-ao-t0-r0').

% send -> authenticate  — sent credentials are authenticated by the recipient
transition_signature(send,     authenticate, 'oa-cc-ao-t0-r0').

% authenticate -> approve  — authenticated credentials support approval of the same purchase context
transition_signature(authenticate, approve, 'aa-t0-c0-o0-r0').

% approve -> pay  — approval clears the same entitlement for payment with the same retailer
transition_signature(approve,  pay,      'a0-t0-cc-oo-r0').

% approve -> send  — approval produces an authorization passed to accounting
transition_signature(approve,  send,     'aa-t0-c0-o0-rc').

% receive -> generate  — received authorization becomes a generated accounting record
transition_signature(receive,  generate, 'aa-t0-co-o0-r0').

% review -> generate  — reviewed payment record drives a revenue entry
transition_signature(review,   generate, 'aa-t0-co-o0-r0').

% generate -> generate  — generated artefact becomes the auxiliary input of the next generated artefact
transition_signature(generate, generate, 'aa-tt-c0-co-r0').

% generate -> modify  — generated artefact becomes the auxiliary input of a subsequent modification
transition_signature(generate, modify,   'aa-tt-c0-co-r0').

% modify -> record  — modified artefact becomes the auxiliary basis of the recorded artefact
transition_signature(modify,   record,   'aa-tt-c0-co-r0').

% record -> generate  — recorded artefact becomes the auxiliary basis of a generated summary artefact
transition_signature(record,   generate, 'aa-tt-c0-co-r0').

% receive -> review  — received artefact is then reviewed by the same holder
transition_signature(receive,  review,   'aa-tt-cc-o0-r0').

% receive -> approve  — received artefact is then approved by the same holder
transition_signature(receive,  approve,  'aa-tt-cc-o0-r0').

% review -> approve  — reviewed artefact and decision context stay aligned
transition_signature(review,   approve,  'a0-t0-cc-oo-r0').

% approve -> generate  — approval of an artefact triggers generation of a downstream artefact
transition_signature(approve,  generate, 'aa-tt-c0-co-r0').

% receive -> activate  — received product key becomes activation tool
transition_signature(receive,  activate, 'aa-t0-ct-o0-r0').

% activate -> install  — activated entitlement stays the installation target
transition_signature(activate, install,  'aa-t0-cc-o0-r0').

% ============================================================================
% NOT PROMOTED: action-locally-variable corpus transitions  (Phase 5 / F2 revert)
% ----------------------------------------------------------------------------
% An earlier Phase 5 step promoted 31 inferred corpus transitions to canonical
% transition_signature/3 facts (one generic encoding per verb pair). That was
% UNSOUND: several of these verb pairs (e.g. receive->send, review->send) have
% slot continuity that varies per action instance, so a single canonical
% encoding SHADOWS transition_signature_for_actions/3's action-local inference
% and forces the wrong signature on other instances. Concretely it broke
% meta_semantic incident_management (im23j receive->send wants 'a0-t0-c0-oa-r0',
% the generic forced 'aa-tt-cc-o0-r0') and the action_local_resolution test.
% RESOLUTION: keep these pairs OUT of the canonical registry and let the
% inference fallback (slot_maps_signature) resolve each instance correctly.
% Provenance is retained in data/proposed_amendments.pl; the amendment_proposer
% may still surface them as proposals for human review, but promotion to a
% single generic fact must be restricted to slot-invariant pairs.
% ============================================================================

% ============================================================================
% FUNDAMENTAL-PAIR TAGS
% ============================================================================

%! signature_fundamental_pair(+From:atom, +To:atom, ?Pair:term) is nondet.
%  Tags each canonical transition signature with the Level-1 fundamental-pattern
%  pair it connects.  Pair = SrcFundamental-TgtFundamental.
%  Used by self_inspect:unmatched_signature/2 to detect signatures that have no
%  fundamental-pair classification and by meta_semantic analysis to group
%  recurrent motifs by structural type rather than lexical verb.
%
%  Fundamental atoms: creation | destruction | movement | info_processing |
%                     process_control | perception | decision_gate

% movement → movement  (source-to-receptor pairs)
signature_fundamental_pair(send,         receive,      movement-movement).
signature_fundamental_pair(transfer,     receive,      movement-movement).
signature_fundamental_pair(request,      receive,      movement-movement).
signature_fundamental_pair(notify,       receive,      movement-movement).

% movement → info_processing
signature_fundamental_pair(receive,      monitor,      movement-info_processing).
signature_fundamental_pair(receive,      review,       movement-info_processing).

% movement → decision_gate
signature_fundamental_pair(send,         authenticate, movement-decision_gate).
signature_fundamental_pair(receive,      approve,      movement-decision_gate).

% movement → process_control
signature_fundamental_pair(receive,      activate,     movement-process_control).

% movement → creation
signature_fundamental_pair(receive,      generate,     movement-creation).

% info_processing → info_processing
signature_fundamental_pair(monitor,      compare,      info_processing-info_processing).
signature_fundamental_pair(modify,       record,       info_processing-info_processing).

% info_processing → creation
signature_fundamental_pair(review,       generate,     info_processing-creation).
signature_fundamental_pair(record,       generate,     info_processing-creation).

% info_processing → decision_gate
signature_fundamental_pair(review,       approve,      info_processing-decision_gate).

% creation → movement  (origination drives distribution)
signature_fundamental_pair(generate,     offer,        creation-movement).
signature_fundamental_pair(generate,     send,         creation-movement).
signature_fundamental_pair(generate,     notify,       creation-movement).

% creation → creation  (cascading generation)
signature_fundamental_pair(generate,     generate,     creation-creation).

% creation → info_processing
signature_fundamental_pair(generate,     modify,       creation-info_processing).

% decision_gate → decision_gate  (chained gate evaluation)
signature_fundamental_pair(authenticate, approve,      decision_gate-decision_gate).

% decision_gate → movement  (gate outcome drives transfer)
signature_fundamental_pair(approve,      pay,          decision_gate-movement).
signature_fundamental_pair(approve,      send,         decision_gate-movement).

% decision_gate → creation  (gate outcome produces artefact)
signature_fundamental_pair(approve,      generate,     decision_gate-creation).

% process_control → movement  (control action enables physical transfer)
signature_fundamental_pair(activate,     install,      process_control-movement).

% movement → perception  (offered knowledge enters receiver awareness)
signature_fundamental_pair(offer,        learn,        movement-perception).

% movement → movement  (forwarding, delivery chain)
signature_fundamental_pair(receive,      deliver,      movement-movement).
signature_fundamental_pair(receive,      pay,          movement-movement).
signature_fundamental_pair(deliver,      notify,       movement-movement).

% movement → creation  (payment triggers record generation)
signature_fundamental_pair(pay,          generate,     movement-creation).

% ============================================================================
% SLOT INDEX MAPS  (for slotflow diagram generation)
% ============================================================================

%! transition_slot_map(+From:atom, +To:atom,
%!                     -SourceSlot:integer, -TargetSlot:integer) is nondet.
%  Individual port connections for Graphviz record-node slotflow diagrams.
%  Slot indices: 0=Actor  1=Tool  2=Content  3=AuxObject  4=Result

% send -> receive
transition_slot_map(send,     receive,  3, 0).   % o -> a
transition_slot_map(send,     receive,  2, 2).   % c -> c
transition_slot_map(send,     receive,  0, 3).   % a -> o

% generate -> learn
legacy_transition_slot_map(generate, learn,    0, 3).   % a -> o
legacy_transition_slot_map(generate, learn,    2, 2).   % c -> c
legacy_transition_slot_map(generate, learn,    3, 3).   % o -> o

% learn -> pay
legacy_transition_slot_map(learn,    pay,      0, 0).   % a -> a  (user)
legacy_transition_slot_map(learn,    pay,      3, 3).   % o -> o  (microsoft)

% run -> install
legacy_transition_slot_map(run,      install,  0, 0).   % a -> a  (user)
legacy_transition_slot_map(run,      install,  1, 1).   % t -> t  (key)
legacy_transition_slot_map(run,      install,  2, 3).   % c -> o  (computer: run target is install destination)

% install -> activate
legacy_transition_slot_map(install,  activate, 0, 0).   % a -> a  (key)
legacy_transition_slot_map(install,  activate, 1, 1).   % t -> t  (key)
legacy_transition_slot_map(install,  activate, 2, 2).   % c -> c  (one_version)

% transfer -> simplify
legacy_transition_slot_map(transfer, simplify, 2, 2).   % c -> c  (windows_distribution)
legacy_transition_slot_map(transfer, simplify, 3, 0).   % o -> a  (microsoft: recipient becomes actor)

% simplify -> send
legacy_transition_slot_map(simplify, send,     0, 0).   % a -> a  (microsoft)
legacy_transition_slot_map(simplify, send,     1, 1).   % t -> t  (dvd)
legacy_transition_slot_map(simplify, send,     2, 2).   % c -> c  (distribution)

% receive -> run
legacy_transition_slot_map(receive,  run,      0, 0).   % a -> a  (user)

% pay -> run
legacy_transition_slot_map(pay,      run,      0, 0).   % a -> a  (user)
legacy_transition_slot_map(pay,      run,      2, 1).   % c -> t  (key: content of pay becomes tool of run)

% transfer -> receive
transition_slot_map(transfer, receive,  3, 0).   % o -> a
transition_slot_map(transfer, receive,  2, 2).   % c -> c
transition_slot_map(transfer, receive,  0, 3).   % a -> o

% receive -> monitor
transition_slot_map(receive,  monitor,  0, 0).   % a -> a
transition_slot_map(receive,  monitor,  2, 2).   % c -> c

% monitor -> compare
transition_slot_map(monitor,  compare,  0, 0).   % a -> a
transition_slot_map(monitor,  compare,  1, 1).   % t -> t
transition_slot_map(monitor,  compare,  2, 2).   % c -> c

% generate -> offer
transition_slot_map(generate, offer,    0, 0).   % a -> a
transition_slot_map(generate, offer,    2, 2).   % c -> c

% offer -> learn
transition_slot_map(offer,    learn,    3, 0).   % o -> a
transition_slot_map(offer,    learn,    2, 2).   % c -> c
transition_slot_map(offer,    learn,    0, 3).   % a -> o

% request -> receive
transition_slot_map(request,  receive,  3, 0).   % o -> a
transition_slot_map(request,  receive,  2, 2).   % c -> c
transition_slot_map(request,  receive,  0, 3).   % a -> o

% notify -> receive
transition_slot_map(notify,   receive,  3, 0).   % o -> a
transition_slot_map(notify,   receive,  2, 2).   % c -> c
transition_slot_map(notify,   receive,  0, 3).   % a -> o

% send -> authenticate
transition_slot_map(send,     authenticate, 3, 0).   % o -> a
transition_slot_map(send,     authenticate, 2, 2).   % c -> c
transition_slot_map(send,     authenticate, 0, 3).   % a -> o

% authenticate -> approve
transition_slot_map(authenticate, approve, 0, 0).   % a -> a

% approve -> pay
transition_slot_map(approve,  pay,      2, 2).   % c -> c
transition_slot_map(approve,  pay,      3, 3).   % o -> o

% approve -> send
transition_slot_map(approve,  send,     0, 0).   % a -> a
transition_slot_map(approve,  send,     4, 2).   % r -> c

% receive -> generate
transition_slot_map(receive,  generate, 0, 0).   % a -> a
transition_slot_map(receive,  generate, 2, 3).   % c -> o

% review -> generate
transition_slot_map(review,   generate, 0, 0).   % a -> a
transition_slot_map(review,   generate, 2, 3).   % c -> o

% generate -> generate
transition_slot_map(generate, generate, 0, 0).   % a -> a
transition_slot_map(generate, generate, 1, 1).   % t -> t
transition_slot_map(generate, generate, 2, 3).   % c -> o

% generate -> modify
transition_slot_map(generate, modify,   0, 0).   % a -> a
transition_slot_map(generate, modify,   1, 1).   % t -> t
transition_slot_map(generate, modify,   2, 3).   % c -> o

% modify -> record
transition_slot_map(modify,   record,   0, 0).   % a -> a
transition_slot_map(modify,   record,   1, 1).   % t -> t
transition_slot_map(modify,   record,   2, 3).   % c -> o

% record -> generate
transition_slot_map(record,   generate, 0, 0).   % a -> a
transition_slot_map(record,   generate, 1, 1).   % t -> t
transition_slot_map(record,   generate, 2, 3).   % c -> o

% receive -> review
transition_slot_map(receive,  review,   0, 0).   % a -> a
transition_slot_map(receive,  review,   1, 1).   % t -> t
transition_slot_map(receive,  review,   2, 2).   % c -> c

% receive -> approve
transition_slot_map(receive,  approve,  0, 0).   % a -> a
transition_slot_map(receive,  approve,  1, 1).   % t -> t
transition_slot_map(receive,  approve,  2, 2).   % c -> c

% review -> approve
transition_slot_map(review,   approve,  2, 2).   % c -> c
transition_slot_map(review,   approve,  3, 3).   % o -> o

% approve -> generate
transition_slot_map(approve,  generate, 0, 0).   % a -> a
transition_slot_map(approve,  generate, 1, 1).   % t -> t
transition_slot_map(approve,  generate, 2, 3).   % c -> o

% receive -> activate
transition_slot_map(receive,  activate, 0, 0).   % a -> a
transition_slot_map(receive,  activate, 2, 1).   % c -> t

% activate -> install
transition_slot_map(activate, install,  0, 0).   % a -> a
transition_slot_map(activate, install,  2, 2).   % c -> c

% ============================================================================
% ACTUAL PARSER VOCABULARY — patterns produced by the NL parser
% (The entries above use original Visual Prolog vocabulary: simplify, run, etc.)
% ============================================================================

% transfer -> send  — created distribution is dispatched
%   trf.Actor(external_agent) -> snd.Actor(external_agent) : a -> a
%   trf.Tool(system)          -> snd.Tool(system)          : t -> t
%   trf.Content(distribution) -> snd.Content(distribution) : c -> c
legacy_transition_signature(transfer, send,    'aa-tt-cc-o0-r0').

% generate -> send  — generated artefact is dispatched
%   gen.Actor(microsoft)  -> snd.Actor(microsoft)  : a -> a
%   gen.Tool(system)      -> snd.Tool(system)      : t -> t
%   gen.Content(for_key)  -> snd.Content(for_key)  : c -> c
transition_signature(generate, send,    'aa-tt-cc-o0-r0').

% send -> modify  — distribution received by microsoft is then modified
%   snd.AuxO(microsoft)       -> mod.Actor(microsoft)      : o -> a
%   snd.Content(distribution) -> mod.Content(distribution) : c -> c
legacy_transition_signature(send,     modify,  'a0-t0-cc-ao-r0').

% modify -> receive  — modified distribution becomes available to user
%   mod.Actor(microsoft)  -> rcv.AuxO(microsoft) : a -> o
%   mod.Content(dist.)    -> rcv.Content(vers.)  : c -> c  (distribution ≈ versions)
legacy_transition_signature(modify,   receive, 'ao-t0-cc-o0-r0').

% receive -> execute  — received version is activated by the user
%   rcv.Actor(user)          -> exe.Actor(user)    : a -> a
%   rcv.Content(all_versions) -> exe.Content(ver.) : c -> c
legacy_transition_signature(receive,  execute, 'aa-t0-cc-o0-r0').

% execute -> install  — activated version is installed
%   exe.Actor(user)       -> ins.Actor(user)       : a -> a
%   exe.Tool(key)         -> ins.Tool(key)         : t -> t
%   exe.Content(version)  -> ins.Content(one_ver.) : c -> c
legacy_transition_signature(execute,  install, 'aa-tt-cc-o0-r0').

% ============================================================================
% SLOT INDEX MAPS — parser vocabulary
% ============================================================================

% transfer -> send
legacy_transition_slot_map(transfer, send,    0, 0).   % a -> a  (external_agent)
legacy_transition_slot_map(transfer, send,    1, 1).   % t -> t  (system)
legacy_transition_slot_map(transfer, send,    2, 2).   % c -> c  (distribution)

% generate -> send
transition_slot_map(generate, send,    0, 0).   % a -> a  (microsoft)
transition_slot_map(generate, send,    1, 1).   % t -> t  (system)
transition_slot_map(generate, send,    2, 2).   % c -> c  (for_key)

% send -> modify
legacy_transition_slot_map(send,     modify,  3, 0).   % o -> a  (recipient becomes actor)
legacy_transition_slot_map(send,     modify,  2, 2).   % c -> c  (distribution)

% modify -> receive
legacy_transition_slot_map(modify,   receive, 0, 3).   % a -> o  (microsoft = source of receive)
legacy_transition_slot_map(modify,   receive, 2, 2).   % c -> c  (distribution ≈ all_versions)

% receive -> execute
legacy_transition_slot_map(receive,  execute, 0, 0).   % a -> a  (user)
legacy_transition_slot_map(receive,  execute, 2, 2).   % c -> c  (all_versions ≈ version)

% execute -> install
legacy_transition_slot_map(execute,  install, 0, 0).   % a -> a  (user)
legacy_transition_slot_map(execute,  install, 1, 1).   % t -> t  (key)
legacy_transition_slot_map(execute,  install, 2, 2).   % c -> c  (version ≈ one_version)

% ============================================================================
% BUSINESS-PROCESS TRANSITION SIGNATURES AND SLOT MAPS
% Covers payment and fulfilment chains not anchored by any existing entry.
% NOTE: receive→send is intentionally omitted — it is symmetric with the
% existing send→receive signature and creates bidirectional cycle pairs that
% prevent topological sort from succeeding.  Forwarding (receive X then re-send
% X) is semantically implied by the existing knowledge-trace rules and does not
% need a generic ordering anchor.
% ============================================================================

% pay -> generate  — payment event triggers a downstream transaction/receipt record
%   pay.AuxObject(payee)    -> gen.Actor(payee)        : o -> a
%   pay.Content(payment)    -> gen.AuxObject(payment)  : c -> o
transition_signature(pay,      generate,'oa-t0-co-o0-r0').
transition_slot_map(pay,       generate, 3, 0).   % o -> a  (payee becomes generator actor)
transition_slot_map(pay,       generate, 2, 3).   % c -> o  (payment becomes auxiliary input)

% generate -> notify  — a generated artefact is immediately announced to a recipient
%   gen.Actor    -> ntf.Actor    : a -> a
%   gen.Tool     -> ntf.Tool     : t -> t
%   gen.Content  -> ntf.Content  : c -> c
transition_signature(generate, notify,  'aa-tt-cc-o0-r0').
transition_slot_map(generate,  notify,  0, 0).   % a -> a  (same actor announces)
transition_slot_map(generate,  notify,  1, 1).   % t -> t  (same system)
transition_slot_map(generate,  notify,  2, 2).   % c -> c  (same artefact announced)

% receive -> deliver  — a received physical item is dispatched onward to the end recipient
%   rcv.Actor    -> dlv.Actor    : a -> a  (shipper)
%   rcv.Tool     -> dlv.Tool     : t -> t  (transport system)
%   rcv.Content  -> dlv.Content  : c -> c  (same physical item)
transition_signature(receive,  deliver, 'aa-tt-cc-o0-r0').
transition_slot_map(receive,   deliver, 0, 0).   % a -> a
transition_slot_map(receive,   deliver, 1, 1).   % t -> t
transition_slot_map(receive,   deliver, 2, 2).   % c -> c

% deliver -> notify  — delivery triggers a confirmation notification (object atoms differ)
%   dlv.Actor    -> ntf.Actor    : a -> a  (shipper)
%   dlv.Tool     -> ntf.Tool     : t -> t  (transport system)
transition_signature(deliver,  notify,  'aa-tt-c0-o0-r0').
transition_slot_map(deliver,   notify,  0, 0).   % a -> a
transition_slot_map(deliver,   notify,  1, 1).   % t -> t

% receive -> pay  — receiving a payment request/invoice precedes settling it
%   rcv.Actor    -> pay.Actor    : a -> a  (payer)
%   rcv.Content  -> pay.Content  : c -> c  (same payment artefact)
transition_signature(receive,  pay,     'aa-t0-cc-o0-r0').
transition_slot_map(receive,   pay,     0, 0).   % a -> a
transition_slot_map(receive,   pay,     2, 2).   % c -> c

% ============================================================================
% ACTION-LOCAL SIGNATURE RESOLUTION
% ============================================================================

%! transition_signature_for_actions(+FromAction:compound, +ToAction:compound,
%!                                  -Encoding:atom) is semidet.
%  Resolves a transition signature for a concrete adjacent action pair.
%  First uses the canonical pattern registry; if no generic entry exists, falls
%  back to local-context inference from equal bound role values.
transition_signature_for_actions(action(_, FromPattern, _, _, _, _, _),
                                 action(_, ToPattern, _, _, _, _, _),
                                 Encoding) :-
    transition_signature(FromPattern, ToPattern, Encoding), !.
transition_signature_for_actions(action(_, FromPattern, _, _, _, _, _),
                                 action(_, ToPattern, _, _, _, _, _),
                                 Encoding) :-
    legacy_transition_signature(FromPattern, ToPattern, Encoding), !.
transition_signature_for_actions(FromAction, ToAction, Encoding) :-
    explicit_action_transition(FromAction, ToAction, Encoding, _SlotMaps), !.
transition_signature_for_actions(FromAction, ToAction, Encoding) :-
    inferred_transition_slot_maps(FromAction, ToAction, SlotMaps),
    SlotMaps \= [],
    slot_maps_signature(SlotMaps, Encoding).

%! transition_slot_map_for_actions(+FromAction:compound, +ToAction:compound,
%!                                 -SourceSlot:integer, -TargetSlot:integer) is nondet.
%  Resolves concrete slot maps for a pair of adjacent actions. Falls back to
%  action-local inference when the pair has no generic registry entry.
transition_slot_map_for_actions(action(_, FromPattern, _, _, _, _, _),
                                action(_, ToPattern, _, _, _, _, _),
                                SourceSlot, TargetSlot) :-
    transition_slot_map(FromPattern, ToPattern, SourceSlot, TargetSlot), !.
transition_slot_map_for_actions(action(_, FromPattern, _, _, _, _, _),
                                action(_, ToPattern, _, _, _, _, _),
                                SourceSlot, TargetSlot) :-
    legacy_transition_slot_map(FromPattern, ToPattern, SourceSlot, TargetSlot), !.
transition_slot_map_for_actions(FromAction, ToAction, SourceSlot, TargetSlot) :-
    explicit_action_transition(FromAction, ToAction, _Encoding, SlotMaps),
    member(SourceSlot-TargetSlot, SlotMaps), !.
transition_slot_map_for_actions(FromAction, ToAction, SourceSlot, TargetSlot) :-
    inferred_transition_slot_maps(FromAction, ToAction, SlotMaps),
    member(SourceSlot-TargetSlot, SlotMaps).

% Some adjacent steps are intentionally process-local control jumps with no
% reusable pattern-level slot continuity. Keep them explicit instead of
% broadening the canonical registry with misleading generic facts.
explicit_action_transition(
    action(wrn25, pay, customer, credit_card, home_premium_license, retail_store, 'license:paid'),
    action(wrn26, send, payment_gateway, payment_gateway, payment_authorization, accounting_system, 'payment_authorization:sent'),
    'a0-t0-c0-o0-r0',
    []).
explicit_action_transition(
    action(rn7, compare, donor_regulatory_network, donor_regulatory_network, inflammatory_cue, packaging_threshold, 'cue:above_threshold'),
    action(rn8, generate, donor_nucleus, donor_nucleus, pri_mirna, donor_genome, 'pri_mirna:generated'),
    'a0-t0-c0-o0-r0',
    []).
explicit_action_transition(
    action(im15h6, modify, level1_consultant, incident_management_system, incident_record, fast_resolution_record, 'incident_record:closed_by_level1'),
    action(im15i, approve, client, client, status_update, resolution_notice, 'status_update:rejected_fast_resolution'),
    'a0-t0-c0-o0-r0',
    []).

inferred_transition_slot_maps(FromAction, ToAction, SlotMaps) :-
    findall(SourceSlot-TargetSlot,
            ( between(0, 4, SourceSlot),
              inferred_slot_target(FromAction, ToAction, SourceSlot, TargetSlot)
            ),
            SlotMaps).

inferred_slot_target(FromAction, ToAction, SourceSlot, TargetSlot) :-
    slot_value(FromAction, SourceSlot, SourceValue),
    meaningful_slot_value(SourceValue),
    preferred_target_slots(SourceSlot, CandidateTargets),
    member(TargetSlot, CandidateTargets),
    slot_value(ToAction, TargetSlot, TargetValue),
    meaningful_slot_value(TargetValue),
    SourceValue == TargetValue,
    !.

slot_value(action(_, _, Actor, _, _, _, _), 0, Actor).
slot_value(action(_, _, _, Tool, _, _, _), 1, Tool).
slot_value(action(_, _, _, _, Object, _, _), 2, Object).
slot_value(action(_, _, _, _, _, AuxObject, _), 3, AuxObject).
slot_value(action(_, _, _, _, _, _, Result), 4, Result).

meaningful_slot_value(Value) :-
    Value \= '',
    Value \= unknown.

preferred_target_slots(0, [0, 3, 1, 2, 4]).
preferred_target_slots(1, [1, 0, 3, 2, 4]).
preferred_target_slots(2, [2, 3, 1, 0, 4]).
preferred_target_slots(3, [3, 0, 2, 1, 4]).
preferred_target_slots(4, [4, 2, 3, 0, 1]).

slot_maps_signature(SlotMaps, Encoding) :-
    findall(Pair,
            ( between(0, 4, SourceSlot),
              slot_code(SourceSlot, SourceCode),
              ( member(SourceSlot-TargetSlot, SlotMaps) ->
                    slot_code(TargetSlot, TargetCode)
              ;     TargetCode = '0'
              ),
              format(atom(Pair), '~w~w', [SourceCode, TargetCode])
            ),
            Pairs),
    atomic_list_concat(Pairs, '-', Encoding).

slot_code(0, a).
slot_code(1, t).
slot_code(2, c).
slot_code(3, o).
slot_code(4, r).

% ============================================================================
% TRANSITION CONTEXT — CORPUS-DERIVED PRECEDING AND FOLLOWING PATTERNS
% ============================================================================
%! transition_context(+From:atom, +To:atom,
%!                    -PrecedingPatterns:list,
%!                    -FollowingPatterns:list) is nondet.
%  Corpus-derived pattern context for each registered transition pair.
%
%  PrecedingPatterns: patterns commonly seen just BEFORE From in processes
%  where the From→To transition occurs across the process library corpus.
%  FollowingPatterns: patterns commonly seen just AFTER To in such processes.
%
%  Source: manual analysis of process_library/ — windows, sales,
%  fraud_detection, rna_transport, incident_management, product_recall.
%
%  Used by priority_topo_sort_full/3 as soft ordering signals when multiple
%  nodes are simultaneously eligible as topological sources.

:- discontiguous transition_context/4.

% send → receive  (canonical source-to-receptor movement chain)
transition_context(send,         receive,
    [generate, transfer, approve, notify, deliver, authenticate],
    [generate, send, review, pay, approve, authenticate, deliver]).

% transfer → receive
transition_context(transfer,     receive,
    [create, generate],
    [generate, send, review]).

% generate → send  (creation followed by dispatch)
transition_context(generate,     send,
    [receive, transfer, approve, generate],
    [receive, review]).

% generate → notify  (creation followed by announcement)
transition_context(generate,     notify,
    [pay, receive, approve, generate],
    [receive, review]).

% generate → generate  (cascading creation)
transition_context(generate,     generate,
    [receive, review, approve, pay, transfer],
    [send, notify, generate]).

% receive → generate  (receipt triggers downstream creation)
transition_context(receive,      generate,
    [send, transfer, notify, receive],
    [send, notify, generate]).

% receive → send  (forwarding: receipt then re-dispatch)
transition_context(receive,      send,
    [send, transfer, notify, receive, generate],
    [receive]).

% receive → review  (receipt followed by inspection)
transition_context(receive,      review,
    [send, generate, notify, transfer],
    [approve, generate, modify, escalate]).

% receive → approve  (receipt followed by decision gate)
transition_context(receive,      approve,
    [send, receive, review, authenticate],
    [send, pay, generate, notify]).

% receive → pay  (receipt of invoice/offer followed by payment)
transition_context(receive,      pay,
    [send, approve, receive, generate],
    [generate, notify]).

% receive → deliver  (physical receipt then onward delivery)
transition_context(receive,      deliver,
    [receive, send, transfer],
    [notify]).

% receive → authenticate  (credential receipt then authentication)
transition_context(receive,      authenticate,
    [send],
    [approve, generate, notify]).

% review → approve  (review feeds into decision gate)
transition_context(review,       approve,
    [receive, generate, monitor, notify],
    [send, pay, generate, notify]).

% review → generate  (review triggers creation)
transition_context(review,       generate,
    [receive, send],
    [send, notify]).

% approve → send  (approval triggers dispatch)
transition_context(approve,      send,
    [receive, review, authenticate],
    [receive, review]).

% approve → pay  (approval clears payment)
transition_context(approve,      pay,
    [receive, review, authenticate],
    [generate, notify, receive]).

% approve → generate  (approval triggers downstream creation)
transition_context(approve,      generate,
    [receive, review, authenticate],
    [send, notify]).

% authenticate → approve  (auth feeds decision gate)
transition_context(authenticate, approve,
    [send, receive],
    [send, pay, generate, notify]).

% pay → generate  (payment triggers record generation)
transition_context(pay,          generate,
    [approve, receive, send],
    [notify, send, receive]).

% notify → receive  (notification is received by the notified party)
transition_context(notify,       receive,
    [generate, deliver, pay, send],
    [generate, review, send, approve]).

% deliver → notify  (delivery triggers confirmation notification)
transition_context(deliver,      notify,
    [receive, send, transfer],
    [receive]).

% monitor → compare  (monitoring feeds comparison)
transition_context(monitor,      compare,
    [receive, generate],
    [generate, notify]).

% compare → generate  (comparison drives risk/result generation)
transition_context(compare,      generate,
    [monitor, receive],
    [send, notify]).

% request → receive  (request followed by delivery)
transition_context(request,      receive,
    [send, generate, review],
    [review, approve, generate]).

% offer → learn  (offer followed by knowledge acquisition)
transition_context(offer,        learn,
    [generate, send],
    [pay, request, receive]).

% ============================================================================
% CORPUS STATISTICS — TRANSITION PAIR OCCURRENCE COUNTS
% ============================================================================
%
%! transition_context_count(+From:atom, +To:atom, -Count:integer) is det.
%  Number of times the From→To transition pair occurs as consecutive steps
%  across all 6 process library corpora (windows, sales, fraud_detection,
%  rna_transport, incident_management, product_recall).
%
%  Source: manual count from process library normalized_step facts.
%  Counts are used in score_topo_candidate to scale the context match score:
%  a high-count transition is a stronger ordering signal than a rare one.
%
%  Scale: 0–3 (sparse corpus), 4–8 (medium), 9+ (dominant pattern).

:- discontiguous transition_context_count/3.

% High-frequency (dominant across all domains)
transition_context_count(send,         receive,      18).
transition_context_count(generate,     send,         14).
transition_context_count(receive,      generate,     10).
transition_context_count(approve,      send,          8).
transition_context_count(generate,     generate,      8).
transition_context_count(receive,      review,        7).
transition_context_count(review,       approve,       7).
transition_context_count(receive,      send,          6).
transition_context_count(generate,     notify,        6).
transition_context_count(notify,       receive,       5).
transition_context_count(approve,      generate,      5).
transition_context_count(receive,      approve,       5).

% Medium frequency
transition_context_count(pay,          generate,      4).
transition_context_count(transfer,     receive,       4).
transition_context_count(receive,      pay,           4).
transition_context_count(authenticate, approve,       4).
transition_context_count(monitor,      compare,       3).
transition_context_count(compare,      generate,      3).
transition_context_count(deliver,      notify,        3).
transition_context_count(receive,      deliver,       3).
transition_context_count(approve,      pay,           3).
transition_context_count(request,      receive,       3).

% Lower frequency (seen in 1–2 domains)
transition_context_count(offer,        learn,         2).
transition_context_count(generate,     offer,         2).
transition_context_count(receive,      authenticate,  2).
transition_context_count(receive,      activate,      1).
transition_context_count(activate,     install,       1).
transition_context_count(send,         authenticate,  1).

% ============================================================================
% QUERY HELPERS
% ============================================================================

%! all_transition_signatures(-Sigs:list) is det.
%  Returns all known signatures as a list of sig(From,To,Enc) terms.
all_transition_signatures(Sigs) :-
    findall(sig(F, T, E), transition_signature(F, T, E), Sigs).
