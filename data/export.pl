:- encoding(utf8).
:- module(export_profiles, [write_profiles/0, profile_rows/1]).
:- use_module('../src/knowledge').
:- use_module(library(csv)).
:- use_module(library(lists)).

% Запуск из корня проекта. В рабочей программе файл CSV не требуется.
write_profiles :-
    profile_rows(Rows),
    csv_write_file('data/profiles.csv', Rows, [encoding(utf8)]).

profile_rows([Header|Rows]) :-
    Header = row('O*NET-SOC', 'Профессия', 'Направление', 'Техника',
                 'Творчество', 'Общение', 'Минимум математики', 'Задача', 'Проба'),
    findall(row(Code, Title, Field, Tech, Art, People, Math, Task, Trial),
            ( job(Id, Name, Domain, Math, Work, Exercise),
              field(Domain, Label, Interests),
              flag_for(tech, Interests, Tech),
              flag_for(art, Interests, Art),
              flag_for(people, Interests, People),
              atom_string(Code, Id), atom_string(Title, Name), atom_string(Field, Label),
              atom_string(Task, Work), atom_string(Trial, Exercise)
            ), Rows).

flag_for(Key, Interests, Flag) :-
    ( memberchk(Key, Interests) -> Flag = 1 ; Flag = 0 ).
