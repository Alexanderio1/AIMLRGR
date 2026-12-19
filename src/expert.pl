:- encoding(utf8).
:- module(expert, [consult_profile/2, explain/4, career/2, questions/1]).
:- use_module(knowledge).
:- use_module(library(error)).
:- use_module(library(lists)).
:- use_module(library(apply)).

% consult_profile(+Answers, -Reply)
% Answers — словарь фактов вида _{art:2, math:1}. Отсутствие ключа не равно 0.
% Состояние консультации принадлежит вызывающему коду, сессии не смешиваются.
consult_profile(Answers, Reply) :-
    must_be(dict, Answers),
    dict_pairs(Answers, _, Pairs),
    maplist(valid_answer, Pairs),
    (   question(Key, _, _, _), \+ get_dict(Key, Answers, _)
    ->  Reply = reply{state:ask, key:Key}
    ;   infer(Answers, Reply)
    ).

% explain(+Answers, ?Title, ?Group, -Steps) — перебор с возвратом.
% Можно запросить все основные варианты или проверить одну профессию.
explain(Answers, Title, Group, Steps) :-
    consult_profile(Answers, Reply),
    Reply.state == result,
    member(Group, [main, others, excluded]),
    get_dict(Group, Reply, Items),
    member(Item, Items),
    job(Item.code, Title, _, _, _, _),
    append(Reply.trace, Item.trace, Steps).

valid_answer(Key-Level) :-
    (   integer(Level), option(Key, Level, _, _)
    ->  true
    ;   domain_error(survey_answer, Key-Level)
    ).

questions(Questions) :-
    findall(question{key:Key, title:Title, text:Text, hint:Hint, options:Options},
            ( question(Key, Title, Text, Hint),
              findall(option{value:V, label:L, hint:H}, option(Key, V, L, H), Options)
            ), Questions).

career(Code, Job) :-
    job(Code, Title, Field, Math, Description, Trial),
    field(Field, Name, Interests),
    Job = career{code:Code, title:Title, field:Field, fieldName:Name,
                 interests:Interests, math:Math, description:Description, trial:Trial}.

infer(Answers, Reply) :-
    profile(Answers, Profile, Steps),
    findall(Rank-Assessment,
            ( career(_, Job), assess(Profile, Job, Rank, Assessment) ),
            Assessments),
    keysort(Assessments, Sorted),
    partition(rejected, Sorted, Rejected, Eligible),
    group_results(Eligible, Main, Others),
    maplist(conclusion(rejected), Rejected, Excluded),
    advice(Profile.mode, Advice),
    Reply = reply{state:result, mode:Profile.mode, field:Profile.field,
                  leaders:Profile.leaders, trace:Steps, advice:Advice,
                  main:Main, others:Others, excluded:Excluded}.

% R1. Ведущие интересы — все максимальные положительные оценки.
% R2. По сочетанию выводим направление. При нулевых интересах
% только математика даёт основание для осторожной гипотезы.
profile(Answers, Profile, [First, Second]) :-
    Peak is max(Answers.tech, max(Answers.art, Answers.people)),
    findall(K, (question(K, _, _, _), K \= math, Peak > 0,
                get_dict(K, Answers, Peak)), Leaders),
    mode(Peak, Answers.math, Mode),
    focus(Mode, Leaders, Field, Second),
    ( Peak =:= 0 -> SecondPart = "Ведущих интересов нет."
    ; Peak =:= 1 -> SecondPart = "Учитываем умеренные интересы."
    ; SecondPart = "Учитываем все сильные интересы." ),
    format(string(First),
           "R1 · Техника ~d, творчество ~d, общение ~d. Максимум ~d из 2. ~s",
           [Answers.tech, Answers.art, Answers.people, Peak, SecondPart]),
    Profile = profile{answers:Answers, leaders:Leaders, field:Field, mode:Mode}.

mode(2, _, focused).
mode(1, _, tentative).
mode(0, M, numbers) :- M > 0.
mode(0, 0, empty).

focus(empty, [], none, "R2 · При нулевых интересах и базовой математике направление не определено.").
focus(numbers, [], numbers, "R2 · Интересы не выражены. Проверяем только задачи с данными по уровню математики.").
focus(_, Leaders, Field, Step) :-
    Leaders = [_|_],
    field(Field, Name, Leaders),
    titles(Leaders, Text),
    format(string(Step), "R2 · ~s → «~s».", [Text, Name]).

titles(Keys, Text) :-
    findall(Label, (member(K, Keys), question(K, Label, _, _)), Labels),
    atomics_to_string(Labels, " + ", Text).

advice(focused, "Начните с практической пробы. Сравните, какие задачи действительно хочется повторить.").
advice(tentative, "Нет ярко выраженного интереса. Это варианты для знакомства, попробуйте одну из задач.").
advice(numbers, "Математическая подготовка позволяет попробовать работу с данными. Интерес к ней стоит проверить отдельно.").
advice(empty, "Для рекомендации пока мало оснований. Посмотрите примеры в каталоге и подумайте, что хотелось бы попробовать.").

% R3. Проверяем интересы. Точное сочетание имеет приоритет над расширенным,
% затем идут варианты, охватывающие только часть ведущих интересов.
fit(P, Job, Fit, Reason) :-
    Required = Job.interests,
    Leaders = P.leaders,
    findall(K, (member(K, Required), get_dict(K, P.answers, 0)), Absent),
    subtract(Leaders, Required, Missed),
    (   P.mode == empty
    ->  Fit = no, Reason = "нет выраженных интересов и подготовки для ветви данных"
    ;   P.field == Job.field
    ->  Fit = exact,
        ( P.mode == numbers -> Reason = "предварительная проба работы с данными"
        ; Reason = "направление совпадает с набором ведущих интересов" )
    ;   Required == []
    ->  Fit = no, Reason = "ветвь данных рассматривается только без выраженных интересов"
    ;   Absent \= []
    ->  Fit = no, titles(Absent, List),
        format(string(Reason), "для этого направления важны интересы с оценкой 0 (~s)", [List])
    ;   Missed == Leaders
    ->  Fit = no, Reason = "не задействован ни один ведущий интерес"
    ;   Missed == []
    ->  Fit = extended, subtract(Required, Leaders, Extra), titles(Extra, List),
        format(string(Reason), "направление дополнительно использует умеренные интересы (~s)", [List])
    ;   length(Missed, Count), Fit = partial(Count), titles(Missed, List),
        format(string(Reason), "профессия охватывает не все ведущие интересы. Не учтено: ~s", [List])
    ).

% R4. Уровень математики — нижняя граница, более высокая подготовка допустима.
% R5. Сравнение по порядку правил, а не по сумме баллов или вероятности.
assess(P, Job, Rank, result{code:Job.code, trace:[Interest, Math]}) :-
    fit(P, Job, Fit, Reason),
    format(string(Interest), "R3 · «~s»: ~s.", [Job.fieldName, Reason]),
    Have = P.answers.math, Need = Job.math,
    Gap is Have - Need,
    ( Gap >= 0 -> Sign = "≥", Verdict = "уровня достаточно"
    ; Sign = "<", Verdict = "для этой задачи нужна дополнительная подготовка" ),
    format(string(Math), "R4 · Математика ~d ~s ~d: ~s.", [Have, Sign, Need, Verdict]),
    (   ( Fit == no ; Gap < 0 )
    ->  Rank = excluded
    ;   priority(Fit, Gap, Rank)
    ).

priority(exact,      Gap, rank(0, 0, Gap)).
priority(extended,   Gap, rank(1, 0, Gap)).
priority(partial(N), Gap, rank(2, N, Gap)).

rejected(excluded-_).

% Все профессии с одинаковым лучшим ключом остаются равноправными.
group_results([], [], []).
group_results([Best-Item|Rest], Main, Others) :-
    partition(same_rank(Best), Rest, Tied, Remaining),
    maplist(conclusion(main), [Best-Item|Tied], Main),
    maplist(conclusion(other), Remaining, Others).

same_rank(R, R-_).

conclusion(Group, Rank-Item, Result) :-
    decision(Group, Rank, Message),
    append(Item.trace, [Message], Steps),
    Result = Item.put(trace, Steps).

decision(rejected, excluded, "R5 · Вариант исключён по условиям R3 или R4.").
decision(main, rank(0, 0, 0), "R5 · Основной вариант. Совпадают и направление, и уровень математики.").
decision(main, rank(0, 0, Gap), "R5 · Основной вариант. Ближайшая доступная нагрузка по математике в этом направлении.") :-
    Gap > 0.
decision(other, rank(0, 0, _), "R5 · Альтернатива. В этом направлении есть задача ближе к вашему уровню математики.").
decision(other, rank(1, 0, _), "R5 · Смежное направление. Сначала показаны точные сочетания интересов.").
decision(other, rank(2, _, _), "R5 · Частичное совпадение. Приоритет у направлений с полным набором ведущих интересов.").
