# DE: домашние задания по инженерии данных (HSE_DE_2026)

Три связанных домашних задания по одной предметной области: **транзакции по банковским картам и фрод**.
Каждое следующее задание продолжает предыдущее.

| ДЗ | Тема | Папка | Результат |
|---|---|---|---|
| ДЗ1 | Модель БД и первичная загрузка | [`hw1/`](hw1/) | схема PostgreSQL (`holders`, `cards`, `cities`, `merchants`, `categories`, `transactions`), загрузка данных Kaggle |
| ДЗ2 | Оркестрация загрузки в Airflow | [`hw2/`](hw2/) | DAG `hw2`: `gen_data -> transform -> create_table_all -> load_data_totable`, слои STG -> ODS, `load_log`, повторный запуск без дублей |
| ДЗ3 | Аналитическая витрина и дашборд | [`hw3/`](hw3/) | view `vitrina`, дашборд Power BI, автоматические проверки (`pytest`) |

Подробности, запуск и проверки - в README каждой папки.

## Как связаны задания

```mermaid
flowchart LR
    H1[ДЗ1: модель БД<br/>+ загрузка Kaggle] --> H2[ДЗ2: Airflow<br/>STG -> ODS, load_log]
    H2 --> H3[ДЗ3: витрина vitrina<br/>+ дашборд + проверки]
```

- Модель ODS из ДЗ1 используется в ДЗ2 и ДЗ3.
- В ДЗ3 повторно не разрабатывались Extract/Load: данные грузятся тем же `init.sql` + `load.sql`.

## Данные

- **Kaggle**: [credit-card-transactions-dataset](https://www.kaggle.com/datasets/priyamchoksi/credit-card-transactions-dataset), 1 296 675 строк (ДЗ1, ДЗ3).
- **Sparkov Data Generation**: генератор синтетических транзакций в папке `Sparkov_Data_Generation/` (ДЗ2).
- **Небольшой пример для ДЗ3**: `hw3/sample/df_sample.csv` (600 синтетических строк), чтобы всё запускалось без Kaggle.

## Быстрый старт (ДЗ3)

Из папки `hw3/` (подробности и все команды - в [`hw3/README.md`](hw3/README.md)):

```bash
cp .env.example .env
mkdir -p init/data && cp sample/df_sample.csv init/data/df.csv
docker compose up -d
# после "PostgreSQL init process complete" в `docker logs de_postgres`:
docker cp load.sql de_postgres:/tmp/load.sql
docker exec de_postgres psql -U postgres -d fraud_de -v ON_ERROR_STOP=1 -1 -f /tmp/load.sql
docker cp vitrina.sql de_postgres:/tmp/vitrina.sql
docker exec de_postgres psql -U postgres -d fraud_de -v ON_ERROR_STOP=1 -f /tmp/vitrina.sql
pip install -r checks/requirements.txt
pytest checks -v
```

## Требования

- Docker и Docker Compose
- Python 3.14 и [uv](https://docs.astral.sh/uv/) (версия указана в `.python-version` каждой папки)
- Для ДЗ3 (дашборд): Power BI Desktop
- Для полных данных Kaggle: `KAGGLE_API_TOKEN` в `.env`

## Структура репозитория

```text
DE/
  .github/workflows/hw3-checks.yml   # автопроверки ДЗ3 в GitHub Actions
  .gitignore
  README.md
  Sparkov_Data_Generation/           # генератор данных (ДЗ2)
  hw1/                               # ДЗ1
  hw2/                               # ДЗ2 (Airflow лежит во вложенной hw2/hw2/)
  hw3/                               # ДЗ3
```

## Секреты и большие файлы

`.env`, токены, Docker volumes, `.venv`, `data/` и большие выгрузки в Git не публикуются.
В каждой папке с настройками есть `.env.example` с именами переменных.
