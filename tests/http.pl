:- encoding(utf8).
:- use_module('../src/server').
:- use_module(library(http/http_client)).
:- use_module(library(http/http_json)).
:- use_module(library(http/thread_httpd)).
:- use_module(library(plunit)).

:- begin_tests(api, [setup(serve(Port)), cleanup(http_stop_server(Port, []))]).

endpoint(Path, URL) :-
    http_current_server(server:http_dispatch, Port),
    format(atom(URL), 'http://127.0.0.1:~d/api/~w', [Port, Path]).

post(Body, Status, Reply) :-
    endpoint(consult, URL),
    http_post(URL, Body, Reply, [status_code(Status), json_object(dict)]).

test(catalog) :-
    endpoint(catalog, URL),
    http_get(URL, Data, [json_object(dict)]),
    assertion(Data.first == "tech"),
    assertion(length(Data.questions,4)),
    assertion(length(Data.jobs,29)).

test(missing) :-
    post(json(_{math:2,tech:0}), 200, Data),
    assertion(Data.key == "art").

test(complete) :-
    post(json(_{tech:2,art:2,people:2,math:1}), 200, Data),
    assertion(Data.state == "result"),
    Data.main = [Job],
    assertion(Job.code == "15-1255.00").

test(invalid, [forall(member(Input, ['{}{}','{"art":1,"art":2}','[]','{"math":3}','abc']))]) :-
    post(atom('application/json',Input), 400, Reply),
    assertion(get_dict(error,Reply,_)).

:- end_tests(api).
