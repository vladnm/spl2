% Natural Language Parser for Process Actions
% Parses English sentences into structured action representations

:- module(natural_language_parser, [
    parse_action/2,
    parse_and_show/1,
    format_result/3,
    pattern_state/2,
    filter_stopwords/2,
    stopword/1
]).

:- use_module(library(dcg/basics)).
:- use_module(library(lists)).

%! stopword(+Word:atom) is det.
%  Defines common English stopwords that should be filtered out during parsing.
stopword(the).
stopword(a).
stopword(an).
stopword(and).
stopword(or).
stopword(but).
stopword(in).
stopword(on).
stopword(at).
stopword(to).
stopword(for).
stopword(of).
stopword(with).
stopword(by).
stopword(from).
stopword(up).
stopword(about).
stopword(into).
stopword(through).
stopword(during).
stopword(before).
stopword(after).
stopword(above).
stopword(below).
stopword(between).
stopword(among).
stopword(is).
stopword(are).
stopword(was).
stopword(were).
stopword(be).
stopword(been).
stopword(being).
stopword(have).
stopword(has).
stopword(had).
stopword(do).
stopword(does).
stopword(did).
stopword(will).
stopword(would).
stopword(could).
stopword(should).

%! filter_stopwords(+Words:list, -FilteredWords:list) is det.
%  Removes stopwords from the word list while preserving important prepositions.
filter_stopwords([], []).
filter_stopwords([Word|Rest], FilteredRest) :-
    stopword(Word),
    \+ important_preposition(Word),
    !,
    filter_stopwords(Rest, FilteredRest).
filter_stopwords([Word|Rest], [Word|FilteredRest]) :-
    filter_stopwords(Rest, FilteredRest).

%! important_preposition(+Word:atom) is det.
%  Defines prepositions that should NOT be filtered as they're important for parsing.
important_preposition(with).
important_preposition(using).
important_preposition(through).
important_preposition(to).
important_preposition(from).
important_preposition(at).
important_preposition(on).
important_preposition(in).
important_preposition(for).

%! parse_action(+Text:text, -Action:compound) is det.
%  Parses natural language text into a structured action term.
%  Action: action(Id, Pattern, Actor, Tool, Object, AuxObject, Result)
parse_action(Text, action(Id, Pattern, Actor, Tool, Object, AuxObject, Result)) :-
    split_string(Text, " ", "", WordStrings),
    maplist(string_lower, WordStrings, LowerStrings),
    maplist(atom_string, Words, LowerStrings),
    filter_stopwords(Words, FilteredWords),
    ( phrase(enhanced_action_phrase(Actor, Pattern, Object, AuxObject, Tool), FilteredWords) ->
        true
    ; phrase(simple_action_phrase(Actor, Pattern, Object, AuxObject, Tool), FilteredWords)
    ),
    flag(sempl_action_counter, N, N+1),
    N1 is N + 1,
    atom_concat(a, N1, Id),
    format_result(Object, Pattern, Result).

%! parse_and_show(+Text:text) is det.
parse_and_show(Text) :-
    parse_action(Text, Action),
    format('Text: ~w~nParsed: ~w~n', [Text, Action]).

% Enhanced DCG rules for complex sentence structures
enhanced_action_phrase(Actor, Pattern, Object, AuxObject, Tool) -->
    optional_the,
    actor_phrase(Actor),
    tool_phrase(Tool),
    action_verb(Pattern),
    optional_preposition,
    optional_the,
    target_actor(AuxActor),
    optional_the,
    object_phrase(Object),
    { (AuxActor = '' -> AuxObject = '' ; AuxObject = AuxActor) }.

enhanced_action_phrase(Actor, Pattern, Object, AuxObject, Tool) -->
    optional_the,
    actor_phrase(Actor),
    tool_phrase(Tool),
    action_verb(Pattern),
    optional_the,
    object_phrase(Object),
    { AuxObject = '', Tool \= '' }.

enhanced_action_phrase(Actor, Pattern, Object, AuxObject, Tool) -->
    optional_the,
    actor_phrase(Actor),
    action_verb(Pattern),
    optional_preposition,
    optional_the,
    target_actor(AuxObject),
    optional_the,
    object_phrase(Object),
    { Tool = '' }.

% Simple DCG rules (fallback)
simple_action_phrase(Actor, Pattern, Object, AuxObject, Tool) -->
    optional_the,
    actor_phrase(Actor),
    action_verb(Pattern),
    object_phrase(Object),
    optional_aux_object(AuxObject),
    optional_tool(Tool).

% Core phrase components
optional_the --> [the] ; [].

actor_phrase(Actor) --> 
    word(Actor), { Actor \= with, Actor \= using, Actor \= through }.

tool_phrase(Tool) -->
    [with], optional_the, compound_word(Tool).
tool_phrase(Tool) -->
    [using], optional_the, compound_word(Tool).
tool_phrase(Tool) -->
    [through], optional_the, compound_word(Tool).
tool_phrase('') --> [].

compound_word(Word) -->
    word(W1), word(W2),
    { atom_concat(W1, '_', T), atom_concat(T, W2, Word) }.
compound_word(Word) --> word(Word).

% Extended action verbs with variations
action_verb(send)      --> [sends] ; [send] ; [pays] ; [pay].
action_verb(receive)   --> [receives] ; [receive] ; [learns] ; [learn].
action_verb(create)    --> [creates] ; [create] ; [writes] ; [write] ; [generates] ; [generate] ; [defines] ; [define].
action_verb(modify)    --> [modifies] ; [modify] ; [edits] ; [edit] ; [simplifies] ; [simplify].
action_verb(approve)   --> [approves] ; [approve] ; [confirms] ; [confirm].
action_verb(review)    --> [reviews] ; [review].
action_verb(think)     --> [thinks], [about] ; [think], [about].
action_verb(analyze)   --> [analyzes] ; [analyze].
action_verb(move)      --> [moves] ; [move].
action_verb(compile)   --> [compiles] ; [compile].
action_verb(execute)   --> [executes] ; [execute] ; [runs] ; [run] ; [activates] ; [activate].
action_verb(install)   --> [installs] ; [install].
action_verb(select)    --> [selects] ; [select].
action_verb(request)   --> [requests] ; [request].
action_verb(notify)    --> [notifies] ; [notify].
action_verb(order)     --> [orders] ; [order].
action_verb(deliver)   --> [delivers] ; [deliver].
action_verb(pickup)    --> [pick_up] ; [picks_up].
action_verb(reboot)    --> [reboots] ; [reboot].
action_verb(connect)   --> [connects] ; [connect].
action_verb(place)     --> [places] ; [place].
action_verb(stream)    --> [streams] ; [stream].
action_verb(display)   --> [shows] ; [show] ; [displays] ; [display].
action_verb(authenticate) --> [authenticates] ; [authenticate] ; [authenicates] ; [authenicate].

object_phrase(Object) --> 
    optional_the,
    compound_word(Object).

target_actor(Actor) -->
    actor_phrase(Actor).
target_actor('') --> [].

optional_preposition -->
    [to] ; [from] ; [at] ; [on] ; [in] ; [for] ; [].

optional_aux_object(Aux) --> [to], optional_the, word(Aux).
optional_aux_object(Aux) --> [from], optional_the, word(Aux).
optional_aux_object(Aux) --> [at], optional_the, word(Aux).
optional_aux_object(Aux) --> [on], optional_the, word(Aux).
optional_aux_object(Aux) --> [for], optional_the, word(Aux).
optional_aux_object('')  --> [].

optional_tool(Tool) --> [using], optional_the, compound_word(Tool).
optional_tool(Tool) --> [with], optional_the, compound_word(Tool).
optional_tool(Tool) --> [through], optional_the, compound_word(Tool).
optional_tool('')    --> [].

word(W) --> [W].

%! format_result(+Object:atom, +Pattern:atom, -Result:atom) is det.
format_result(Object, Pattern, Result) :-
    pattern_state(Pattern, State),
    atom_concat(Object, ':', T0),
    atom_concat(T0, State, Result).

%! pattern_state(+Pattern:atom, -State:atom) is det.
pattern_state(send, sent).
pattern_state(receive, received).
pattern_state(create, created).
pattern_state(modify, modified).
pattern_state(approve, approved).
pattern_state(review, reviewed).
pattern_state(think, analyzed).
pattern_state(analyze, analyzed).
pattern_state(move, moved).
pattern_state(compile, compiled).
pattern_state(execute, executed).
pattern_state(install, installed).
pattern_state(select, selected).
pattern_state(request, requested).
pattern_state(notify, notified).
pattern_state(order, ordered).
pattern_state(deliver, delivered).
pattern_state(pickup, picked_up).
pattern_state(reboot, rebooted).
pattern_state(connect, connected).
pattern_state(place, placed).
pattern_state(stream, streamed).
pattern_state(display, displayed).
pattern_state(authenticate, authenticated).
pattern_state(_, processed).

% End of natural language parser module

