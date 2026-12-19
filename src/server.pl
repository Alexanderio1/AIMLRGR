:- encoding(utf8).
:- module(server, [serve/1]).
:- use_module(expert).
:- use_module(library(http/http_server)).
:- use_module(library(http/http_files)).
:- use_module(library(http/http_json)).
:- use_module(library(http/http_client)).
:- use_module(library(http/json)).
:- use_module(library(lists)).

:- prolog_load_context(directory, Root),
   file_directory_name(Root, Project),
   directory_file_path(Project, web, Assets),
   http_handler(root(.), http_reply_from_files(Assets, [not_found(404)]), [prefix]).
:- http_handler(root(api/catalog), catalog, [method(get)]).
:- http_handler(root(api/consult), consultation, [method(post)]).

serve(Port) :-
    http_server(http_dispatch, [port('127.0.0.1':Port)]).

catalog(_) :-
    questions(Questions),
    findall(Job, career(_, Job), Jobs),
    consult_profile(_{}, First),
    reply_json_dict(_{questions:Questions, jobs:Jobs, first:First.key}).

% Клиент отправляет только текущие ответы. Сервер не сохраняет анкеты.
consultation(Request) :-
    (   memberchk(content_length(Length), Request), Length =< 2048,
        memberchk(content_type(Type), Request),
        sub_atom(Type, 0, _, _, 'application/json'),
        http_read_data(Request, Text, [to(string)]),
        setup_call_cleanup(open_string(Text, In), read_profile(In, Answers), close(In)),
        is_dict(Answers),
        catch(consult_profile(Answers, Reply), error(domain_error(survey_answer,_),_), fail)
    ->  reply_json_dict(Reply)
    ;   reply_json_dict(_{error:"Ожидается JSON с ответами от 0 до 2."}, [status(400)])
    ).

read_profile(In, Answers) :-
    catch(json_read_dict(In, Answers), error(_,_), fail),
    read_string(In, _, Tail),
    normalize_space(string(""), Tail).
