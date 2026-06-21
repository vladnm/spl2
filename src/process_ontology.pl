:- module(process_ontology, [
    declared_entity_context/3,
    declared_entity_contexts_for_entities/2,
    declared_entity_context_summary/3,
    resolved_entity_context/3,
    material_entity_context/2
]).

:- use_module(library(lists)).

:- use_module(process_library_registry, [process_module/2]).

declared_entity_context(Entity, Context, Domain) :-
    process_module(Domain, Module),
    catch(Module:process_entity_context(Entity, Context), _, fail).

declared_entity_contexts_for_entities(Entities, Contexts) :-
    findall(entity_context(Entity, Context, Domain),
            ( member(Entity, Entities),
              declared_entity_context(Entity, Context, Domain)
            ),
            RawContexts),
    sort(RawContexts, Contexts).

declared_entity_context_summary(Entity, Domains, Contexts) :-
    entity_context_summary(Entity, Domains, Contexts).

resolved_entity_context(Entity, informational, explicit_mixed_context(Domains, Contexts)) :-
    entity_context_summary(Entity, Domains, Contexts),
    ( memberchk(mixed, Contexts)
    ; ( memberchk(physical, Contexts), memberchk(informational, Contexts) )
    ), !.
resolved_entity_context(Entity, physical, explicit_context(Domains, physical)) :-
    entity_context_summary(Entity, Domains, [physical]), !.
resolved_entity_context(Entity, informational, explicit_context(Domains, informational)) :-
    entity_context_summary(Entity, Domains, [informational]).

material_entity_context(Entity, explicit_material_context(Domains, Contexts)) :-
    entity_context_summary(Entity, Domains, Contexts),
    ( memberchk(physical, Contexts)
    ; memberchk(mixed, Contexts)
    ).

entity_context_summary(Entity, Domains, Contexts) :-
    findall(Domain-Context,
            declared_entity_context(Entity, Context, Domain),
            Pairs),
    Pairs \= [],
    findall(Domain, member(Domain-_, Pairs), RawDomains),
    findall(Context, member(_-Context, Pairs), RawContexts),
    sort(RawDomains, Domains),
    sort(RawContexts, Contexts).