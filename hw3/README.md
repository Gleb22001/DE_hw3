# ДЗ3. Аналитическая витрина и дашборд

Витрина `vitrina` строится из ODS (таблицы транзакций по картам, ДЗ1/ДЗ2) и подключена к дашборду в Power BI.
Автоматические проверки лежат в `checks/` и запускаются одной командой (`pytest`).

> Места в угловых скобках `<<...>>` заполняются результатами ваших запусков.

## 1. Связь с ДЗ1 и ДЗ2

- **ДЗ1**: модель БД по фрод-транзакциям (`holders`, `cards`, `cities`, `merchants`, `categories`, `transactions`) и загрузка данных из Kaggle.
- **ДЗ2**: оркестрация загрузки в Airflow (STG -> ODS, `ON CONFLICT DO NOTHING`, `load_log`). Папка `hw2/` внутри `hw3/` - копия решения ДЗ2 для справки, для запуска ДЗ3 она не нужна.
- **ДЗ3**: используется та же модель ODS (`load_log` расширен счётчиками по таблицам). Поверх ODS построена витрина и дашборд.
  Extract/Load повторно не разрабатывался: данные грузятся тем же `init.sql` + `load.sql`, что и раньше.

## 2. Потребитель и вопросы

Потребитель: аналитик банка, который смотрит структуру карточных расходов.

1. В каких категориях средний чек выше всего?
2. Как средний чек зависит от времени суток (`morning / midday / evening / night`)?
3. Где выше доля фродовых операций и как показатели меняются по месяцам?

## 3. Источник и выборка

- **Полные данные**: Kaggle `priyamchoksi/credit-card-transactions-dataset`, 1 296 675 строк. Скачиваются и подготавливаются в `notebooks/etl.ipynb` (нужен `KAGGLE_API_TOKEN` в `.env`), результат пишется в `init/data/df.csv`.
- **Небольшой вход для проверки**: `sample/df_sample.csv`, 600 синтетических транзакций (генератор `sample/make_sample.py`, `seed=42`, персональных данных нет). Позволяет воспроизвести всё без Kaggle.
- Большие выгрузки и `.env` в Git не попадают (см. `.gitignore`).

## 4. Путь данных

```mermaid
flowchart LR
    A[Kaggle CSV / sample CSV] --> B[etl.ipynb: типизация, age, part_day]
    B --> C[init/data/df.csv]
    C --> D[STG: таблица all<br/>init.sql]
    D --> E[ODS: holders, cards, cities,<br/>merchants, categories, transactions<br/>load.sql]
    E --> F[(VIEW public.vitrina<br/>vitrina.sql)]
    F --> G[Power BI: vitrina.pbix]
    F --> H[checks/test_vitrina.py]
```

## 5. Проект витрины

**Гранулярность**: одна строка = одна комбинация `category x part_day x trans_year x trans_month`.
**Ключ**: `(category, part_day, trans_year, trans_month)`.

| Поле | Роль | Правило расчёта |
|---|---|---|
| `category` | измерение | `categories.category` через `transactions.category_id` |
| `part_day` | измерение | `morning` 06:00-12:00, `midday` 12:00-18:00, `evening` 18:00-23:59:59, `night` 00:00-06:00 (считается в `etl.ipynb`) |
| `trans_year`, `trans_month` | измерения | из даты транзакции |
| `cnt_trans` | показатель | `COUNT(*)` |
| `avg_amt` | показатель, USD | `ROUND(AVG(amt), 2)` |
| `sum_amt` | показатель, USD | `ROUND(SUM(amt), 2)` |
| `cnt_cards` | показатель | `COUNT(DISTINCT card_id)`, **не складывается между группами** |
| `cnt_merchants` | показатель | `COUNT(DISTINCT merchant_id)`, **не складывается между группами** |
| `fraud_share` | показатель, доля 0..1 | `ROUND(AVG(is_fraud), 4)` |

**Фильтр включения**: `amt IS NOT NULL AND amt > 0` (пустые и нулевые суммы в расчёт не входят).

**Физическое представление**: обычный `VIEW` (`CREATE OR REPLACE VIEW`, файл `vitrina.sql`).
Почему view: витрина всегда отражает текущее состояние ODS, не хранит копию данных и не требует отдельного расписания.
Обновление: полный пересчёт при каждом запросе к view; в Power BI данные обновляются кнопкой «Обновить».
Повторное выполнение `vitrina.sql` на том же входе даёт тот же результат (проверяется тестом `test_rebuild_view_is_idempotent`).

## 6. Запуск после клонирования

Требования: Docker + Docker Compose, Python 3.14 и [uv](https://docs.astral.sh/uv/) (или любой Python с `pip`).
Все команды выполняются из папки `hw3/`.

```bash
# 1. Настройки (значения по умолчанию подходят для локального запуска)
cp .env.example .env

# 2. Вход: небольшой пример (для полных данных см. раздел 3 и notebooks/etl.ipynb)
mkdir -p init/data
cp sample/df_sample.csv init/data/df.csv

# 3. PostgreSQL; при первом старте init.sql создаёт таблицы и грузит STG-таблицу "all"
docker compose up -d
# дождитесь строки "PostgreSQL init process complete" в `docker logs de_postgres`

# 4. STG -> ODS (одной транзакцией, иначе load_id не проставится)
docker cp load.sql de_postgres:/tmp/load.sql
docker exec de_postgres psql -U postgres -d fraud_de -v ON_ERROR_STOP=1 -1 -f /tmp/load.sql

# 5. Витрина
docker cp vitrina.sql de_postgres:/tmp/vitrina.sql
docker exec de_postgres psql -U postgres -d fraud_de -v ON_ERROR_STOP=1 -f /tmp/vitrina.sql

# 6. Запрос к сохранённому объекту
docker exec de_postgres psql -U postgres -d fraud_de -c "SELECT * FROM vitrina ORDER BY category, trans_year, trans_month, part_day LIMIT 10;"
```

Если в `.env` указан другой `DB_USER`, подставьте его вместо `postgres`.

Повтор на том же входе (STG пересоздаётся и заполняется из того же `df.csv`, затем снова `load.sql`):

```bash
docker exec de_postgres psql -U postgres -v ON_ERROR_STOP=1 -f /docker-entrypoint-initdb.d/init.sql
docker exec de_postgres psql -U postgres -d fraud_de -v ON_ERROR_STOP=1 -1 -f /tmp/load.sql
```

## 7. Автоматические проверки

```bash
uv add --dev pytest        # один раз
uv run pytest checks -v
# либо: pip install psycopg2-binary pytest python-dotenv && pytest checks -v
```

Подключение берётся из `.env` (`DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASS`, `DB_NAME`). Переменная `EXPECTED_TRANSACTIONS` (необязательно) задаёт ожидаемое число строк в ODS.

| Проверка | Что проверяет |
|---|---|
| `test_vitrina_not_empty` | витрина не пустая |
| `test_grain_key_is_unique` | ключ `category, part_day, trans_year, trans_month` уникален |
| `test_required_fields_not_null` | нет `NULL` в ключевых полях и показателях |
| `test_part_day_values_are_valid` | `part_day` только из четырёх допустимых значений |
| `test_total_count_matches_ods` | `SUM(cnt_trans)` = число транзакций ODS с `amt > 0` |
| `test_total_amount_matches_ods` | `SUM(sum_amt)` = `SUM(amt)` по ODS (допуск на округление) |
| `test_avg_amt_per_group_matches_ods` | `avg_amt` каждой группы = независимый `AVG(amt)` по ODS для той же группы |
| `test_row_level_consistency` | `avg_amt * cnt_trans ~ sum_amt`, `fraud_share` в [0,1], `cnt_cards <= cnt_trans` |
| `test_bi_average_of_group_avgs_matches_ods` (по `category` и по `part_day`) | значение диаграмм BI (`AVG(avg_amt)`) = среднее от средних групп, посчитанное по ODS |
| `test_bi_max_of_group_avgs_matches_ods` | значение карточек `Max of avg_amt` = максимум средних групп по ODS |
| `test_rebuild_view_is_idempotent` | повторное создание view не меняет содержимое (хэш результата) |
| `test_ods_has_no_duplicate_transactions` | после повторных загрузок в ODS нет дублей `trans_num` |

Результат на `sample/df_sample.csv` после двух загрузок подряд: `13 passed`.

Те же проверки запускаются автоматически в GitHub Actions (`.github/workflows/hw3-checks.yml` в корне репозитория): поднимается PostgreSQL, пример загружается дважды, строится витрина, выполняется `pytest`.

### Повтор обработки того же входа

| Вход | Момент | `count(*)` в `transactions` | `count(DISTINCT trans_num)` | строк в `vitrina` | `SUM(cnt_trans)` |
|---|---|---|---|---|---|
| `sample/df_sample.csv` | после запуска 1 | 600 | 600 | 270 | 600 |
| `sample/df_sample.csv` | после запуска 2 (тот же вход) | 600 | 600 | 270 | 600 |
| полный Kaggle-набор | после запуска 1 | <<число>> | <<число>> | <<число>> | <<число>> |
| полный Kaggle-набор | после запуска 2 | <<число>> | <<число>> | <<число>> | <<число>> |

Скриншоты: <<вставить>>.

## 8. Дашборд (Power BI)

Файл `vitrina.pbix`. Источник: PostgreSQL `localhost:5433`, база `fraud_de`, объект `public.vitrina`.
Если после клонирования обновление не работает: «Главная -> Преобразовать данные -> Параметры источника данных» и укажите `localhost:5433` и `fraud_de`.

Карточки (все построены на `vitrina`, деньги в долларах США):

1. «Средняя сумма транзакций по категориям» - столбчатая диаграмма (сравнение групп).
2. «Средняя сумма транзакций по времени в сутках» - столбчатая диаграмма.
3. «Максимальные значения по категориям, доллары» - KPI-карточки `Max of avg_amt` для `entertainment` и `food_dining`.
4. <<динамика по `trans_year`/`trans_month` или детальная таблица - добавить и описать>>

Срез: <<срез по `trans_year` и/или `category`; указать, какие карточки он меняет, а какие нет>>.

**Как считаются метрики.** Витрина агрегирована до `category x part_day x year x month`. В диаграммах стоит агрегация `Average of avg_amt`: это **среднее по группам витрины**, где каждая группа (месяц и время суток) имеет одинаковый вес независимо от числа транзакций в ней. Это не средний чек по всем транзакциям категории: такое значение считается как `SUM(sum_amt) / SUM(cnt_trans)` и может отличаться (оба варианта есть в `checks/bi_reconcile.sql`). В карточках `Max of avg_amt` берётся максимум по группам.

`cnt_cards` и `cnt_merchants` между группами не суммируются (distinct-count); в карточках их можно показывать только в разрезе одной группы.

![Дашборд](docs/dashboard.png)

### Сверка BI с SQL

Запросы: `checks/bi_reconcile.sql`. Фильтры в BI и в SQL одинаковые. Те же значения проверяются автоматически тестами `test_bi_*`.

| Показатель | Фильтр | BI | SQL | Совпало |
|---|---|---|---|---|
| Max of avg_amt | category = entertainment | 102,56 | <<результат запроса 1>> | <<да/нет>> |
| Max of avg_amt | category = food_dining | 86,46 | <<результат запроса 1>> | <<да/нет>> |
| Average of avg_amt | category = travel | <<из BI>> | <<результат запросов 2 и 3>> | <<да/нет>> |

## 9. Ограничения

- Витрина - view: при большом ODS каждый запрос пересчитывает агрегат (оптимизация и инкрементальное обновление не делались).
- `cnt_cards` и `cnt_merchants` не аддитивны.
- Показатели `Average of avg_amt` в BI - это среднее по группам витрины, а не средний чек по транзакциям (см. раздел 8); для среднего по транзакциям используется `SUM(sum_amt) / SUM(cnt_trans)` (запрос 5 в `checks/bi_reconcile.sql`).
- Дашборд Power BI лежит в репозитории как `.pbix`; пересоздать его можно по разделу 8 и SQL из `vitrina.sql`.

## 10. Структура папки

```text
hw3/
  README.md
  .env.example, .gitignore, pyproject.toml, uv.lock
  docker-compose.yml          # PostgreSQL
  init/init.sql               # DDL + загрузка STG
  load.sql                    # STG -> ODS
  vitrina.sql                 # витрина (view)
  vitrina.pbix                # дашборд Power BI
  notebooks/etl.ipynb         # Extract/Transform полных данных
  sample/                     # небольшой вход и его генератор
  checks/                     # автоматические проверки и сверка с BI
  docs/dashboard.png          # скриншот дашборда
  hw2/                        # копия решения ДЗ2 (справочно)
```
