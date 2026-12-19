:- encoding(utf8).
:- use_module(src/server).
:- initialization(main, main).

main(Argv) :-
    ( Argv = [] -> Port = 3000
    ; Argv = [Value], atom_number(Value, Port), integer(Port), between(1,65535,Port)
    -> true
    ; writeln(user_error, "Запуск: swipl -q -s web.pl -- 3000"), halt(1) ),
    serve(Port),
    format("Вектор · http://127.0.0.1:~d/ · Ctrl+C для остановки~n", [Port]),
    thread_get_message(stop).
