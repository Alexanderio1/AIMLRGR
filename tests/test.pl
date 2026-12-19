:- encoding(utf8).
:- use_module('../src/expert').
:- use_module('../src/knowledge').
:- use_module('../src/cli').
:- use_module('../data/export').
:- use_module(library(plunit)).
:- use_module(library(csv)).
:- use_module(library(lists)).
:- use_module(library(apply)).

:- begin_tests(consultation).

test(first_question, true(R == reply{state:ask,key:tech})) :-
    consult_profile(_{}, R).

test(ask_missing_only, true(R == reply{state:ask,key:people})) :-
    consult_profile(_{tech:0, math:1, art:0}, R).

test(reject_unknown, [throws(error(domain_error(survey_answer, age-20), _))]) :-
    consult_profile(_{age:20}, _).

test(reject_invalid, [forall(member(Bad, [-1, 3, 2.0, "2", null, true, []])),
                      throws(error(domain_error(survey_answer, math-Bad), _))]) :-
    consult_profile(_{math:Bad}, _).

test(technical_tie, true(Titles == ["Инженер по фотонике", "Инженер-робототехник"])) :-
    setof(T, explain(_{tech:2,art:0,people:0,math:2}, T, main, _), Titles).

test(creative, true(Titles == ["Иллюстратор", "Сценарист"])) :-
    findall(T, explain(_{tech:0,art:2,people:0,math:0}, T, main, _), Titles).

test(communication, true(Titles == ["Преподаватель математики"])) :-
    findall(T, explain(_{tech:1,art:0,people:2,math:2}, T, main, _), Titles).

test(secondary_interest) :-
    A = _{tech:2,art:1,people:0,math:1},
    once(explain(A, "Техник ветрогенераторов", main, _)),
    once(explain(A, "Промышленный дизайнер", others, _)),
    once(explain(A, "Дизайнер интерьера", excluded, _)).

test(mixed_tie_and_math) :-
    A = _{tech:2,art:2,people:0,math:1},
    findall(T, explain(A, T, main, _), First),
    assertion(First == ["Звукорежиссёр","Промышленный дизайнер"]),
    once(explain(A, "Архитектор", excluded, [_,_,_,Rule,_])),
    assertion(sub_string(Rule, _, _, _, "1 < 2")),
    findall(T, explain(A.put(math, 2), T, main, _), Second),
    assertion(Second == ["Картограф","Архитектор"]).

test(all_interests, true(Titles == ["Инженер по эргономике"])) :-
    findall(T, explain(_{tech:2,art:2,people:2,math:2}, T, main, _), Titles).

test(no_strong_interest) :-
    once(consult_profile(_{tech:0,art:1,people:1,math:1}, R)),
    assertion(R.mode == tentative),
    assertion(R.field == media).

test(no_interest) :-
    once(consult_profile(_{tech:0,art:0,people:0,math:0}, R)),
    assertion(R.mode == empty),
    assertion(R.main == []),
    assertion(R.others == []).

test(only_math) :-
    once(consult_profile(_{tech:0,art:0,people:0,math:1}, R)),
    assertion(R.mode == numbers),
    R.main = [Item],
    assertion(Item.code == "43-9111.00").

:- end_tests(consultation).

:- begin_tests(knowledge).

data_path(Name, File) :-
    source_file(csv_codes(_,_), Path),
    file_directory_name(Path, Dir),
    directory_file_path(Dir, '../data', Data),
    directory_file_path(Data, Name, File).

test(export_matches_knowledge) :-
    data_path('profiles.csv', File),
    csv_read_file(File, Rows, [encoding(utf8)]),
    profile_rows(Expected),
    assertion(Rows == Expected).

test(source_and_facts_agree) :-
    data_path('onet.csv', File),
    csv_read_file(File, [_Header|Rows], [convert(false)]),
    maplist(csv_codes, Rows, Codes),
    findall(Code, career(Code, _), Facts),
    msort(Facts, Sorted),
    msort(Codes, Sorted),
    sort(Facts, Unique),
    assertion(Unique == Sorted),
    assertion(length(Unique, 29)).

csv_codes(row(Atom, _, _), Code) :- atom_string(Atom, Code).

test(all_domains_have_entry_level) :-
    forall(field(Field, _, _),
           ( (Field == numbers -> Level = 1 ; Level = 0),
             job(_, _, Field, Level, _, _) )).

test(each_question_has_three_choices) :-
    questions(Questions),
    assertion(length(Questions, 4)),
    forall(member(Q, Questions),
           (findall(N, (member(Choice,Q.options), N = Choice.value), [0,1,2]))).

:- end_tests(knowledge).

:- begin_tests(exhaustive).

profile(p{tech:T, art:A, people:P, math:M}) :-
    between(0,2,T), between(0,2,A), between(0,2,P), between(0,2,M).

% Каждый допустимый ввод имеет единственный отчёт. Каждый код объяснён
% ровно один раз. У выбранных профессий нет невыполненных требований.
test(all_profiles, [forall(profile(A))]) :-
    findall(R, consult_profile(A, R), [Result]),
    assertion(Result.state == result),
    append(Result.main, Result.others, Eligible),
    append(Eligible, Result.excluded, All),
    findall(Code, job(Code,_,_,_,_,_), Codes),
    findall(Code, (member(I,All), Code=I.code), Seen),
    msort(Codes, Sorted), msort(Seen, Sorted),
    (   A == p{tech:0,art:0,people:0,math:0}
    ->  assertion(Eligible == [])
    ;   assertion(Result.main \== [])
    ),
    forall(member(E, Eligible),
           ( career(E.code, J), J.math =< A.math,
             forall(member(K, J.interests), (get_dict(K,A,V), V > 0)) )),
    forall(member(E, All),
           (append(Result.trace, E.trace, Steps),
            maplist(step_number, Steps, ["R1","R2","R3","R4","R5"]))).

step_number(Step, Number) :- sub_string(Step, 0, 2, _, Number).

test(every_job_can_lead) :-
    setof(Title, A^Steps^(profile(A), explain(A, Title, main, Steps)), Reachable),
    setof(T, C^F^L^D^P^job(C,T,F,L,D,P), Titles),
    assertion(Titles == Reachable).

:- end_tests(exhaustive).

:- begin_tests(dialogue).

dialogue_output(Known, Input, Output) :-
    current_input(Old),
    setup_call_cleanup(
        open_string(Input, Stream),
        ( set_input(Stream), with_output_to(string(Output), once(start(Known))) ),
        ( set_input(Old), close(Stream) )).

test(correct_and_inspect) :-
    dialogue_output(_{tech:2, math:1}, "мимо\n0\nназад\n2\n0\n17-1011.00\n\n", Text),
    assertion(\+ sub_string(Text, _, _, _, "Нравится разбираться")),
    forall(member(S, ["Нужна одна цифра", "Звукорежиссёр", "Архитектор", "R5 · Вариант исключён"]),
           sub_string(Text, _, _, _, S)).

test(interrupted, [forall(member(Line, ["", "выход\n", "1\nq\n"]))]) :-
    dialogue_output(_{}, Line, Text),
    assertion(sub_string(Text, _, _, _, "Опрос прерван")),
    assertion(\+ sub_string(Text, _, _, _, "Ход вывода")).

:- end_tests(dialogue).
