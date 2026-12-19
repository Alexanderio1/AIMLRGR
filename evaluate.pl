:- encoding(utf8).
:- use_module(src/expert).
:- use_module(src/knowledge).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- initialization(evaluate, main).

profile(p{tech:T, art:A, people:P, math:M}) :-
    between(0,2,T), between(0,2,A), between(0,2,P), between(0,2,M).

% Базовый метод выбирает все профессии ведущего направления, игнорируя
% математику. Сравниваем только случаи, где есть положительный интерес.
baseline(A, Codes) :-
    Peak is max(A.tech, max(A.art, A.people)),
    Peak > 0,
    findall(K, (member(K,[tech,art,people]), get_dict(K,A,Peak)), Interests),
    field(Field, _, Interests),
    findall(C, job(C,_,Field,_,_,_), Codes).

evaluate :-
    findall(A-Codes,
            (profile(A), consult_profile(A, R),
             findall(C, (member(Item,R.main), C=Item.code), Codes)),
            Full),
    length(Full, Total),
    findall(A-Cs, (member(A-Cs, Full), Cs \= []), Covered),
    length(Covered, Count),
    findall(C, (member(_-Cs, Full), member(C,Cs)), Codes),
    sort(Codes, Unique), length(Unique, Reached),
    format("Всего профилей ~d. Есть вариант для пробы у ~d. Профессий в основных вариантах ~d.~n",
           [Total, Count, Reached]),
    findall(P-B, (member(P-_,Full), baseline(P,B)), Base),
    findall(P-F, (member(P-F,Full), memberchk(P-_,Base)), Comparable),
    length(Base, N),
    format("Профилей с ненулевыми интересами для сравнения: ~d.~n", [N]),
    stats("Только ведущие интересы", Base),
    stats("Основные варианты экспертной системы", Comparable).

stats(Name, Rows) :-
    findall(C, (member(_-Cs, Rows), member(C,Cs)), All),
    findall(C, (member(A-Cs,Rows), member(C,Cs), job(C,_,_,Min,_,_), Min > A.math), Above),
    length(Rows, N), length(All, Total), length(Above, Conflicts),
    Avg is Total / N,
    format("~s: ~d рекомендаций, в среднем ~2f на профиль. Выше уровня математики: ~d.~n",
           [Name, Total, Avg, Conflicts]).
