:- module(dot_review, [
    review_dot_files/2,
    review_dot_file/2
]).

:- use_module(library(readutil)).

review_dot_files(DotPaths, Findings) :-
    findall(file_findings(Path, FileFindings),
            ( member(Path, DotPaths),
              review_dot_file(Path, FileFindings),
              FileFindings \= []
            ),
            Findings).

review_dot_file(Path, Findings) :-
    ( catch(read_file_to_string(Path, DotText, []), _, fail) ->
        findall(Finding,
                dot_finding(Path, DotText, Finding),
                RawFindings),
        sort(RawFindings, Findings)
    ;   % The DOT source could not be read at review time.  The dot pre-review
        % is an observability aid, not part of engine semantics, so a missing or
        % unreadable scratch artifact must never abort the enclosing session.
        % Record it as a benign finding and continue.
        Findings = [unreadable_dot_source(Path)]
    ).

dot_finding(Path, _DotText, syntax_error(Path)) :-
    exists_file(Path),
    format(atom(Cmd), 'dot -Tdot "~w" -o /dev/null', [Path]),
    catch(shell(Cmd, RetCode), _, RetCode = 1),
    RetCode =\= 0.
dot_finding(Path, DotText, missing_digraph(Path)) :-
    \+ sub_string(DotText, _, _, _, 'digraph ').
dot_finding(Path, DotText, missing_graph_label(Path)) :-
    \+ sub_string(DotText, _, _, _, '  label="').
dot_finding(Path, DotText, missing_edges(Path)) :-
    \+ sub_string(DotText, _, _, _, ' -> ').
dot_finding(Path, DotText, firebrick_without_unreachable_label(Path)) :-
    sub_string(DotText, _, _, _, 'firebrick'),
    \+ sub_string(DotText, _, _, _, 'UNREACHABLE').
dot_finding(Path, DotText, unreachable_marker_outside_corrected_view(Path)) :-
    sub_string(DotText, _, _, _, 'UNREACHABLE'),
    \+ sub_string(Path, _, _, _, '-corrected.dot').
dot_finding(Path, DotText, duplicate_edge_labels(Path, Duplicates)) :-
    extract_edge_labels(DotText, Labels),
    duplicated_members(Labels, Duplicates),
    Duplicates \= [].

extract_edge_labels(DotText, Labels) :-
    split_string(DotText, "\n", "\r", Lines),
    findall(Label,
            ( member(Line, Lines),
              sub_string(Line, _, _, _, ' -> '),
              sub_string(Line, _, _, _, 'label="'),
              once(extract_label(Line, Label))
            ),
            Labels).

extract_label(Line, LabelAtom) :-
    sub_string(Line, Start, _, _, 'label="'),
    LabelStart is Start + 7,
    sub_string(Line, LabelStart, _, _, LabelTail),
    sub_string(LabelTail, LabelLen, _, _, '"];'),
    sub_string(LabelTail, 0, LabelLen, _, LabelString),
    atom_string(LabelAtom, LabelString).

duplicated_members(Items, Duplicates) :-
    msort(Items, Sorted),
    duplicated_members_sorted(Sorted, [], Duplicates0),
    sort(Duplicates0, Duplicates).

duplicated_members_sorted([], Acc, Acc).
duplicated_members_sorted([Item, Item|Rest], Acc, Duplicates) :-
    !,
    drop_same(Item, Rest, Tail),
    duplicated_members_sorted(Tail, [Item|Acc], Duplicates).
duplicated_members_sorted([_|Rest], Acc, Duplicates) :-
    duplicated_members_sorted(Rest, Acc, Duplicates).

drop_same(_, [], []).
drop_same(Item, [Item|Rest], Tail) :-
    !,
    drop_same(Item, Rest, Tail).
drop_same(_, Rest, Rest).