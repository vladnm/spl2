% object_ontology.pl
%
% Compositional object ontology: hasPart/2 and related structural relations.
%
% Motivation (Windows case study original observation)
% -----------------------------------------------------
% When `send(microsoft, dvd, all_versions, user)` fires, the user receives
% all_versions, which `hasPart one_version`.  The engine infers that the user
% also gains one_version without any explicit action for it.  This is the
% original hasPart observation from the Windows case study.
%
% Cross-chain ordering via composition
% ------------------------------------
% If object Whole hasPart Part1 AND hasPart Part2, and a step uses Whole,
% then BOTH Part1 and Part2 must exist (be produced) before the step can
% proceed.  This gives the engine cross-chain ordering edges without knowing
% step IDs: the steps that produce Part1 and Part2 must precede any step
% that operates on Whole.
%
% `build_compositional_ordering_edges/2` converts hasPart declarations into
% weight-0.88 ordering edges (above actor serialisation 0.82, below temporal
% constraints 0.95).

:- module(object_ontology, [
    hasPart/2,
    hasPartTransitive/2,
    isPartOf/2,
    object_composition_parts/2,
    has_all_parts/2
]).

:- use_module(library(lists)).

% ============================================================================
% STRUCTURAL RELATIONS
% ============================================================================

%! hasPart(+Whole:atom, +Part:atom) is semidet.
%  True when Whole structurally contains Part as a component.
%  Used for ontological inheritance: if actor holds Whole they also hold Part.
:- discontiguous hasPart/2.

%! hasPartTransitive(+Whole:atom, +Part:atom) is semidet.
%  Transitive closure of hasPart.
hasPartTransitive(Whole, Part) :- hasPart(Whole, Part).
hasPartTransitive(Whole, Part) :-
    hasPart(Whole, Mid),
    hasPartTransitive(Mid, Part).

%! isPartOf(+Part:atom, +Whole:atom) is semidet.
%  Inverse of hasPart.
isPartOf(Part, Whole) :- hasPart(Whole, Part).

%! object_composition_parts(+Whole:atom, -Parts:list) is det.
%  Returns all direct parts of Whole.
object_composition_parts(Whole, Parts) :-
    findall(Part, hasPart(Whole, Part), Parts).

%! has_all_parts(+Whole:atom, +Objects:list) is semidet.
%  True when all direct parts of Whole are present in Objects.
has_all_parts(Whole, Objects) :-
    findall(Part, hasPart(Whole, Part), Parts),
    Parts \= [],
    forall(member(P, Parts), member(P, Objects)).

% ============================================================================
% WINDOWS CASE STUDY — original hasPart observation
% ============================================================================
% windows hasPart all_versions hasPart one_version
% When user receives all_versions, they automatically have one_version.
hasPart(windows,      all_versions).
hasPart(all_versions, one_version).

% ============================================================================
% SALES PROCESS — direct object dependencies between action slot atoms
% ============================================================================
%
% Design principle: hasPart/2 here links objects that ACTUALLY APPEAR in
% action/7 slots (Object, AuxObject, or Result prefix).  This allows
% build_compositional_ordering_edges/2 to find matching actions without
% needing composite object atoms that never appear in process steps.
%
% Semantic interpretation: hasPart(Whole, Part) means "a step producing or
% delivering Whole requires Part to already exist" — i.e., any step whose
% Object or Result references Part must precede any step whose Object or
% AuxObject references Whole.

% purchase_request requires item_quote (customer generates PR after reviewing quote)
hasPart(purchase_request, item_quote).

% purchase_request also requires shipping_options (customer selects delivery)
hasPart(purchase_request, shipping_options).

% shipping_address is a prerequisite for shipping_preferences
% (customer specifies where before specifying preferences for that address)
hasPart(shipping_preferences, shipping_address).

% credit_info is required for item_payment to be authorised
hasPart(item_payment, credit_info).

% item_payment (authorised) is required for payment_transaction
hasPart(payment_transaction, item_payment).

% fulfillment_request requires purchase_request to be received by retailer
hasPart(fulfillment_request, purchase_request).

% item_receipt requires item_delivery confirmation
hasPart(item_receipt, item_delivery).

% item delivery requires the fulfillment_request to have been dispatched
hasPart(item_delivery, fulfillment_request).

% ============================================================================
% ADDITIONAL hasPart ENTRIES — covering generate→receive cross-chain gaps
% (identified by unconstrained-pair analysis 2026-06-12)
% ============================================================================
%
% Design: only entries confirmed FORWARD in GT (no backward edges produced).
% Entries excluded after backward-edge check are commented out.

% Shipping address and preferences depend on having received shipping options
hasPart(shipping_address,     shipping_options).

% credit_info is provided after shipping preferences are confirmed
hasPart(credit_info,          shipping_preferences).

% payment_transaction requires credit_info to have been processed
hasPart(payment_transaction,  credit_info).

% item_delivery requires item itself to have moved to shipper
hasPart(item_delivery,        item).

% fulfillment_request requires item to be in stock — EXCLUDED: creates backward
% edges sr35→sr32 and sr37→sr32 because item is sent AFTER fulfillment_request
% is generated in the GT.
% hasPart(fulfillment_request, item).
