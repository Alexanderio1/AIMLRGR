# Источник профессий

[onet.csv](onet.csv) содержит 29 выбранных строк из 1 016 записей таблицы
[Occupation Data](https://www.onetcenter.org/dictionary/29.2/excel/occupation_data.html)
базы [O*NET 29.2](https://www.onetcenter.org/db_releases.html). В каждой строке
есть код O*NET-SOC, название и описание работы на английском. Это справочник
профессий, в нём нет ответов абитуриентов или меток правильного выбора.

Использована копия таблицы из [onetjobsInf 0.1.29](https://pypi.org/project/onetjobsInf/0.1.29/)
(файл `onetjobsInf/src_data/Occupation Data.txt` внутри wheel).
SHA-256 исходного TSV: `63e6029d3d30ff5c7cf39b5304a733b77a409e01c65ae7095fe92f6d18d74a66`.
Изменены выборка, порядок и формат таблицы. Текст строк сохранён.

В [базе знаний](../src/knowledge.pl) по тому же коду записаны русские названия,
адаптированные примеры работы и авторские упражнения. Группировка по интересам
и уровни математики — учебные допущения автора, а не оценки из O*NET.
Они описывают отдельные задачи и не заменяют проверку требований к образованию
или квалификации в конкретной стране.

Источник данных: O*NET® 29.2 Database, U.S. Department of Labor, Employment
and Training Administration (USDOL/ETA). [Лицензия CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
USDOL/ETA не утверждало и не тестировало эти изменения или рекомендации.
[Условия использования O*NET](https://www.onetcenter.org/license_db.html).
