% location_ontology.pl
%
% Ontology of locations as a semantic dimension of process actions.
%
% Motivation
% ----------
% The AuxObject slot of action/7 holds the recipient or destination of an
% action.  When that slot is expressed as a bare atom (e.g., `customer`),
% the engine knows WHO but not WHERE.  Location is one of the two physical
% parameters (alongside time) that ground process semantics in the real world.
%
% Structured AuxObject
% --------------------
% To stay backward-compatible, the AuxObject slot accepts either form:
%   - atom         — legacy/implicit form: `customer`, `retail_store`, …
%   - at(Actor, Location)  — explicit form: `at(customer, delivery_address)`
%   - at(Actor, _)         — explicit actor, location unspecified
%
% A Location term is either:
%   - A location atom registered here via location/3
%   - no_location          — sentinel for "location not known"
%   - virtual(SystemAtom)  — for digital/informational endpoints
%
% Location hierarchy and properties allow the engine to derive ordering
% constraints from convergence (two sub-processes converge at the same
% physical location → they must both complete before any action AT that
% location can begin) and to validate physical plausibility (you cannot
% receive a physical object at a virtual location).
%
% Universal ordering principle (generalising process_step_precedes)
% ----------------------------------------------------------------
% Instead of naming step IDs:
%   process_step_precedes(sales, sr31, sr34).
%
% Declare location facts:
%   location(retail_store_office, physical, [actor(retail_store)]).
%   location(retail_store_warehouse, physical, [actor(retail_store)]).
%
% The engine then derives: any action whose object converges AT
% retail_store_office must precede any action that is conditional on that
% object being present at retail_store_warehouse — without ever naming steps.
%
% Action before/after facts (universal pre/post-conditions)
% ---------------------------------------------------------
% Some facts are universally true for a pattern regardless of domain.
% These are declared as pattern_precondition/2 and pattern_postcondition/2.
% The engine uses them to derive additional ordering edges that pattern-level
% causal_link/4 cannot express because they are not object-flow relationships
% but state-of-the-world facts.

:- module(location_ontology, [
    location/3,
    location_type/2,
    location_property/3,
    location_actor/2,
    location_address/2,
    location_contains/2,
    location_adjacent/2,
    locations_share_actor/2,
    physical_location/1,
    virtual_location/1,
    aux_object_actor/2,
    aux_object_location/2,
    pattern_precondition/2,
    pattern_postcondition/2
]).

% ============================================================================
% LOCATION TAXONOMY
% ============================================================================

%! location(+Id:atom, +Type:atom, +Properties:list) is det.
%  Registers a location with its type and property list.
%
%  Type:
%    physical  — material place with address/coordinates (warehouse, store,
%                delivery address, port, lab, hospital, vehicle …)
%    virtual   — digital/informational endpoint (email inbox, system queue,
%                database, web portal, API endpoint …)
%    hybrid    — entity that has both a physical seat AND a digital presence
%                (e.g. a bank branch: physical counter + online portal)
%
%  Properties (all optional, any subset may appear):
%    actor(A)              — primary agent/organisation resident at this location
%    address(Addr)         — street / postal address atom
%    geo(Lat, Lon)         — WGS-84 decimal-degree coordinates
%    contains(SubLocId)    — this location physically contains SubLocId
%    adjacent(OtherLocId)  — co-located or immediately reachable
%    system(SystemAtom)    — backing software system (for virtual locations)

:- discontiguous location/3.
:- discontiguous location_address/2.
:- discontiguous location_adjacent/2.
:- discontiguous location_contains/2.

% ---------------------------------------------------------------------------
% Generic / reusable location atoms
% (Process library files add process-specific locations)
% ---------------------------------------------------------------------------

% Physical: generic commercial locations
location(store_floor,          physical, []).
location(warehouse,            physical, []).
location(warehouse_floor,      physical, [contains(storage_shelves)]).
location(storage_shelves,      physical, [contains(warehouse_floor)]).
location(loading_dock,         physical, [adjacent(warehouse)]).
location(delivery_address,     physical, []).    % instantiated per process entity
location(postal_address,       physical, []).

% Physical: transport
location(in_transit,           physical, []).    % object moving between locations
location(vehicle,              physical, [adjacent(in_transit)]).
location(post_office,          physical, [adjacent(loading_dock)]).

% Virtual: digital channels
location(email_inbox,          virtual,  [system(email_system)]).
location(web_portal,           virtual,  [system(web_browser)]).
location(payment_gateway_queue,virtual,  [system(payment_gateway)]).
location(system_queue,         virtual,  []).

% Hybrid: institutional locations
location(bank_branch,          hybrid,   []).
location(retail_store_front,   hybrid,   [actor(retail_store)]).
location(retail_store_back,    physical, [actor(retail_store),
                                          adjacent(retail_store_front)]).

% ---------------------------------------------------------------------------
% SALES PROCESS — specific locations
% Used by process_library/sales/sales.pl to annotate AuxObject slots with
% at(Actor, Location) so the engine can derive ordering from location
% convergence rather than from hardcoded process_step_precedes facts.
% ---------------------------------------------------------------------------

% Retail store locations
location(retail_store_office,    hybrid,   [actor(retail_store)]).    % backoffice: accounting, payment processing
location(retail_store_warehouse, physical, [actor(retail_store),      % fulfilment: stock picking and packing
                                             adjacent(retail_store_office)]).

% Customer locations
location(customer_home,          physical, [actor(customer)]).         % delivery destination
location(customer_device,        virtual,  [actor(customer),
                                             system(web_browser)]).    % browser / checkout portal
location(customer_email_inbox,   virtual,  [actor(customer),
                                             system(customer_email)]).

% Shipper locations
location(shipper_depot,          physical, [actor(shipper)]).          % shipper origin / sorting hub
location(shipper_server_loc,     virtual,  [actor(shipper),
                                             system(shipper_server)]).

% Payment gateway location
location(payment_gateway_server, virtual,  [actor(payment_gateway),
                                             system(payment_gateway)]).

% ============================================================================
% DERIVED ACCESSORS
% ============================================================================

%! location_type(+Id:atom, -Type:atom) is semidet.
location_type(Id, Type) :- location(Id, Type, _).

%! location_property(+Id:atom, +Key:atom, -Value) is nondet.
%  Extracts a named property from the location's property list.
location_property(Id, actor,    V) :- location(Id, _, Ps), member(actor(V),    Ps).
location_property(Id, address,  V) :- location(Id, _, Ps), member(address(V),  Ps).
location_property(Id, geo,      V) :- location(Id, _, Ps), member(geo(V),      Ps).
location_property(Id, system,   V) :- location(Id, _, Ps), member(system(V),   Ps).
location_property(Id, contains, V) :- location(Id, _, Ps), member(contains(V), Ps).
location_property(Id, adjacent, V) :- location(Id, _, Ps), member(adjacent(V), Ps).

%! location_actor(+Id:atom, -Actor:atom) is semidet.
location_actor(Id, Actor) :- location_property(Id, actor, Actor).

%! location_address(+Id:atom, -Address:atom) is semidet.
location_address(Id, Addr) :- location_property(Id, address, Addr).

%! location_contains(+Outer:atom, +Inner:atom) is semidet.
%  True when Outer physically contains Inner (direct or transitive).
location_contains(Outer, Inner) :-
    location_property(Outer, contains, Inner).
location_contains(Outer, Inner) :-
    location_property(Outer, contains, Mid),
    location_contains(Mid, Inner).

%! location_adjacent(+A:atom, +B:atom) is semidet.
%  True when A and B are declared adjacent (symmetric).
location_adjacent(A, B) :- location_property(A, adjacent, B).
location_adjacent(A, B) :- location_property(B, adjacent, A).

%! locations_share_actor(+Loc1:atom, +Loc2:atom) is semidet.
%  True when both locations belong to the same actor.
locations_share_actor(Loc1, Loc2) :-
    location_actor(Loc1, Actor),
    location_actor(Loc2, Actor).

%! physical_location(+Id:atom) is semidet.
physical_location(Id) :- location(Id, physical, _).
physical_location(Id) :- location(Id, hybrid, _).

%! virtual_location(+Id:atom) is semidet.
virtual_location(Id) :- location(Id, virtual, _).

% ============================================================================
% STRUCTURED AuxObject ACCESSORS
% ============================================================================
%
% The AuxObject slot of action/7 may be:
%   - a plain atom             : actor is that atom, location is no_location
%   - at(Actor, Location)      : fully specified
%   - at(Actor, _)             : actor known, location unspecified

%! aux_object_actor(+AuxObject, -Actor:atom) is det.
aux_object_actor(at(Actor, _), Actor) :- !.
aux_object_actor(Actor,        Actor) :- atom(Actor), !.
aux_object_actor(_,            unspecified_agent).

%! aux_object_location(+AuxObject, -Location) is det.
%  Returns no_location for plain atoms (backward-compatible).
aux_object_location(at(_, Loc), Loc)         :- nonvar(Loc), !.
aux_object_location(at(_, _),   no_location) :- !.
aux_object_location(_,          no_location).

% ============================================================================
% UNIVERSAL PATTERN PRE/POST-CONDITIONS
% ============================================================================
%
%! pattern_precondition(+Pattern:atom, +Condition:term) is nondet.
%  Domain-independent facts that are true BEFORE the given pattern fires.
%  Conditions are typed terms:
%    object_exists(Role)         — the Role slot entity must exist
%    actor_has(Role)             — Actor holds the Role-slot entity
%    location_reachable(LocRole) — the AuxObject's location is reachable
%    gate_state(Role, State)     — Role entity has the given disposition state
%
%! pattern_postcondition(+Pattern:atom, +Condition:term) is nondet.
%  Domain-independent facts that are true AFTER the given pattern fires.
%    aux_object_receives(Role)          — AuxObject now holds the Role entity
%    actor_no_longer_has(Role)          — Actor has relinquished Role entity (for source movements)
%    result_state_set(StateAtom)        — Result encodes new entity state
%    location_changed(SourceRole, DestRole) — object physically moved

:- discontiguous pattern_precondition/2.
:- discontiguous pattern_postcondition/2.

% --- Creation patterns ---
% generate: Actor must hold the Tool and the AuxObject (source material).
pattern_precondition(generate,  actor_has(tool)).
pattern_postcondition(generate, actor_has(object)).      % Actor now holds the created object
pattern_postcondition(generate, result_state_set(created)).

% --- Source-movement patterns (send, deliver, transfer, ship, notify) ---
% send: Object must exist and Actor must currently hold it.
pattern_precondition(send,      object_exists(object)).
pattern_precondition(send,      actor_has(object)).
pattern_postcondition(send,     aux_object_receives(object)).   % AuxObject now holds it
pattern_postcondition(send,     actor_no_longer_has(object)).   % Actor relinquishes it
pattern_postcondition(send,     result_state_set(sent)).
pattern_postcondition(send,     location_changed(actor_location, aux_object_location)).

pattern_precondition(deliver,   object_exists(object)).
pattern_precondition(deliver,   actor_has(object)).
pattern_postcondition(deliver,  aux_object_receives(object)).
pattern_postcondition(deliver,  actor_no_longer_has(object)).
pattern_postcondition(deliver,  result_state_set(delivered)).
pattern_postcondition(deliver,  location_changed(actor_location, aux_object_location)).

pattern_precondition(transfer,  object_exists(object)).
pattern_postcondition(transfer, aux_object_receives(object)).
pattern_postcondition(transfer, result_state_set(transferred)).
pattern_postcondition(transfer, location_changed(actor_location, aux_object_location)).

pattern_precondition(notify,    object_exists(object)).
pattern_postcondition(notify,   aux_object_receives(object)).   % informational copy
pattern_postcondition(notify,   result_state_set(notified)).

% --- Receptor-movement patterns (receive, pick_up) ---
% receive: the Object must already have been sent (an Actor must hold it somewhere).
pattern_precondition(receive,   object_exists(object)).
pattern_precondition(receive,   location_reachable(aux_object_location)). % must be reachable
pattern_postcondition(receive,  actor_has(object)).             % Actor now holds it
pattern_postcondition(receive,  result_state_set(received)).

pattern_precondition(pay,       object_exists(object)).        % payment amount
pattern_precondition(pay,       actor_has(object)).
pattern_precondition(pay,       gate_state(object, approved)). % must be approved
pattern_postcondition(pay,      aux_object_receives(object)).  % payee receives payment
pattern_postcondition(pay,      result_state_set(paid)).

% --- Information processing ---
pattern_precondition(review,    object_exists(object)).
pattern_precondition(review,    actor_has(object)).
pattern_postcondition(review,   result_state_set(reviewed)).

pattern_precondition(approve,   object_exists(object)).
pattern_precondition(approve,   actor_has(object)).
pattern_postcondition(approve,  gate_state(object, approved)).
pattern_postcondition(approve,  result_state_set(approved)).

pattern_precondition(authenticate, object_exists(object)).
pattern_postcondition(authenticate, gate_state(object, authenticated)).
pattern_postcondition(authenticate, result_state_set(authenticated)).

% --- Perception ---
pattern_precondition(learn,     object_exists(object)).
pattern_postcondition(learn,    actor_has(object)).             % informational hold
pattern_postcondition(learn,    result_state_set(learned)).
