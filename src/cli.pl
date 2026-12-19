:- encoding(utf8).
:- module(cli, [start/0, start/1]).
:- use_module(expert).
:- use_module(knowledge).
:- use_module(library(readutil)).
:- use_module(library(lists)).

start :- start(_{}).

start(Known) :-
    writeln("Выбор профессии · Экспертная система"),
    writeln("Введите 0, 1 или 2. Команды: назад, выход."),
    dialogue(Known, []).

dialogue(Answers, History) :-
    consult_profile(Answers, Reply),
    (   Reply.state == ask
    ->  ask(Reply.key),
        read_line_to_string(current_input, Line),
        handle(Line, Reply.key, Answers, History)
    ;   show_result(Reply)
    ).

ask(Key) :-
    question(Key, Title, Text, Hint),
    format("~n~s. ~s~n~s~n", [Title, Text, Hint]),
    forall(option(Key, V, Label, Example),
           format("  ~d — ~s (~s)~n", [V, Label, Example])),
    write("> "), flush_output.

handle(end_of_file, _, _, _) :- !, writeln("Опрос прерван.").
handle(Line, Key, Answers, History) :-
    normalize_space(string(Trimmed), Line),
    string_lower(Trimmed, Input),
    (   memberchk(Input, ["выход", "q"])
    ->  writeln("Опрос прерван.")
    ;   memberchk(Input, ["назад", "b"])
    ->  ( History = [Previous|Rest]
        -> dialogue(Previous, Rest)
        ;  writeln("Это первый вопрос."), dialogue(Answers, History) )
    ;   nth0(Level, ["0","1","2"], Input)
    ->  dialogue(Answers.put(Key, Level), [Answers|History])
    ;   writeln("Нужна одна цифра от 0 до 2."), dialogue(Answers, History)
    ).

show_result(R) :-
    writeln("\nХод вывода"),
    maplist(writeln, R.trace),
    (   R.main == []
    ->  writeln("Подходящих вариантов нет.")
    ;   writeln("\nОсновные варианты"),
        maplist(show_job, R.main),
        ( R.others == [] -> true
        ; writeln("\nДругие варианты"), list_jobs(R.others) )
    ),
    format("~n~s~n", [R.advice]),
    review(R).

show_job(Item) :-
    career(Item.code, Job),
    format("~n~s (~s)~n~s~n", [Job.title, Job.code, Job.description]),
    maplist(writeln, Item.trace),
    format("Попробуйте: ~s~n", [Job.trial]).

list_jobs(Items) :-
    forall((member(Item, Items), career(Item.code, Job)),
           format("  ~s — ~s~n", [Job.code, Job.title])).

review(R) :-
    write("\nКод профессии для объяснения, «все», «заново» или Enter для выхода: "),
    flush_output,
    read_line_to_string(current_input, Line),
    (   Line == end_of_file -> true
    ;   normalize_space(string(Input), Line),
        review_input(Input, R)
    ).

review_input(Input, R) :-
    (   memberchk(Input, ["", "выход", "q"]) -> true
    ;   Input == "заново" -> start
    ;   Input == "все"
    ->  writeln("Основные варианты"), list_jobs(R.main),
        writeln("Другие варианты"), list_jobs(R.others),
        writeln("Вне подбора"), list_jobs(R.excluded), review(R)
    ;   member(Group, [R.main, R.others, R.excluded]),
        member(Item, Group), Item.code == Input
    ->  maplist(writeln, R.trace), show_job(Item), review(R)
    ;   writeln("Код не найден. Введите «все», чтобы увидеть список."), review(R)
    ).
