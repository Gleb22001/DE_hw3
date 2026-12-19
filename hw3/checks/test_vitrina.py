"""Автоматические проверки витрины `vitrina` (ДЗ3).

Запуск из папки hw3:   pytest checks -v
Подключение берётся из переменных окружения или файла .env:
DB_HOST, DB_PORT, DB_USER, DB_PASS, DB_NAME.
Необязательно: EXPECTED_TRANSACTIONS=600 - ожидаемое число строк в ODS (для проверки повтора).
"""
import hashlib
import os
from pathlib import Path

import psycopg2
import pytest

try:
    from dotenv import load_dotenv

    load_dotenv(Path(__file__).resolve().parents[1] / ".env")
except ImportError:  # python-dotenv не обязателен, если переменные заданы в окружении
    pass

VITRINA_SQL = Path(__file__).resolve().parents[1] / "vitrina.sql"
GRAIN = "category, part_day, trans_year, trans_month"
TOL = 0.01  # допуск на округление avg_amt/sum_amt до центов в витрине


@pytest.fixture(scope="module")
def cur():
    conn = psycopg2.connect(
        host=os.getenv("DB_HOST", "localhost"),
        port=os.getenv("DB_PORT", "5433"),
        user=os.environ["DB_USER"],
        password=os.environ["DB_PASS"],
        dbname=os.getenv("DB_NAME", "fraud_de"),
    )
    with conn.cursor() as c:
        yield c
    conn.rollback()
    conn.close()


def one(cur, sql):
    cur.execute(sql)
    return cur.fetchone()[0]


# ---------- 1. Ключ и обязательные поля ----------

def test_vitrina_not_empty(cur):
    assert one(cur, "SELECT count(*) FROM vitrina") > 0


def test_grain_key_is_unique(cur):
    """Гранулярность витрины: category x part_day x trans_year x trans_month."""
    dup = one(cur, f"""
        SELECT count(*) FROM (
            SELECT {GRAIN} FROM vitrina GROUP BY {GRAIN} HAVING count(*) > 1
        ) d""")
    assert dup == 0, f"найдено {dup} дублей ключа гранулярности"


def test_required_fields_not_null(cur):
    bad = one(cur, """
        SELECT count(*) FROM vitrina
        WHERE category IS NULL OR part_day IS NULL OR trans_year IS NULL
           OR trans_month IS NULL OR cnt_trans IS NULL OR avg_amt IS NULL
           OR sum_amt IS NULL OR cnt_cards IS NULL OR cnt_merchants IS NULL
           OR fraud_share IS NULL""")
    assert bad == 0, f"{bad} строк с NULL в обязательных полях"


def test_part_day_values_are_valid(cur):
    bad = one(cur, "SELECT count(*) FROM vitrina "
                   "WHERE part_day NOT IN ('morning','midday','evening','night')")
    assert bad == 0


# ---------- 2. Содержательная сверка показателей витрины с деталями (ODS) ----------

def test_total_count_matches_ods(cur):
    """Сумма cnt_trans по витрине = число транзакций ODS с amt > 0 (правило включения)."""
    vit = one(cur, "SELECT sum(cnt_trans) FROM vitrina")
    ods = one(cur, "SELECT count(*) FROM transactions WHERE amt IS NOT NULL AND amt > 0")
    assert vit == ods


def test_total_amount_matches_ods(cur):
    """sum_amt округлён до центов по каждой группе, поэтому допуск 0.005 * число групп."""
    groups = one(cur, "SELECT count(*) FROM vitrina")
    vit = one(cur, "SELECT sum(sum_amt) FROM vitrina")
    ods = one(cur, "SELECT sum(amt) FROM transactions WHERE amt IS NOT NULL AND amt > 0")
    assert abs(float(vit) - float(ods)) <= 0.005 * groups + 0.01


def test_avg_amt_per_group_matches_ods(cur):
    """avg_amt каждой группы витрины = независимый AVG(amt) по ODS для той же группы."""
    cur.execute(f"""
        SELECT count(*) FROM vitrina v
        JOIN (
            SELECT c.category, t.part_day, t.trans_year, t.trans_month, avg(t.amt) AS a
            FROM transactions t JOIN categories c ON c.id = t.category_id
            WHERE t.amt > 0
            GROUP BY c.category, t.part_day, t.trans_year, t.trans_month
        ) d USING ({GRAIN})
        WHERE abs(v.avg_amt - d.a) > {TOL}""")
    assert cur.fetchone()[0] == 0


def test_row_level_consistency(cur):
    """avg_amt * cnt_trans ~ sum_amt, доли в [0,1], cnt_cards/cnt_merchants <= cnt_trans."""
    bad = one(cur, """
        SELECT count(*) FROM vitrina
        WHERE abs(sum_amt - avg_amt * cnt_trans) > 0.005 * cnt_trans + 0.01
           OR fraud_share < 0 OR fraud_share > 1
           OR cnt_cards > cnt_trans OR cnt_merchants > cnt_trans
           OR avg_amt <= 0""")
    assert bad == 0


# ---------- 3. Показатели дашборда (Average / Max of avg_amt по группам витрины) ----------

GROUP_AVG_FROM_ODS = """
    SELECT c.category, t.part_day, t.trans_year, t.trans_month, avg(t.amt) AS a
    FROM transactions t JOIN categories c ON c.id = t.category_id
    WHERE t.amt > 0
    GROUP BY c.category, t.part_day, t.trans_year, t.trans_month"""


@pytest.mark.parametrize("dim", ["category", "part_day"])
def test_bi_average_of_group_avgs_matches_ods(cur, dim):
    """Диаграммы BI показывают AVG(avg_amt) по группам витрины (среднее по группам).
    Сверка: то же значение, посчитанное независимо из ODS (среднее от средних групп)."""
    cur.execute(f"""
        WITH d AS ({GROUP_AVG_FROM_ODS})
        SELECT v.{dim}, v.x, d2.x
        FROM (SELECT {dim}, avg(avg_amt) AS x FROM vitrina GROUP BY {dim}) v
        JOIN (SELECT {dim}, avg(a) AS x FROM d GROUP BY {dim}) d2 USING ({dim})""")
    rows = cur.fetchall()
    assert rows, "нет данных для сверки"
    for key, vit, ods in rows:
        assert abs(float(vit) - float(ods)) < TOL, key


def test_bi_max_of_group_avgs_matches_ods(cur):
    """Карточки 'Max of avg_amt' по категории = максимум средних по группам, посчитанный по ODS."""
    cur.execute(f"""
        WITH d AS ({GROUP_AVG_FROM_ODS})
        SELECT v.category, v.m, d2.m
        FROM (SELECT category, max(avg_amt) AS m FROM vitrina GROUP BY category) v
        JOIN (SELECT category, max(a) AS m FROM d GROUP BY category) d2 USING (category)""")
    rows = cur.fetchall()
    assert rows, "нет данных для сверки"
    for category, vit, ods in rows:
        assert abs(float(vit) - float(ods)) < TOL, category


# ---------- 4. Повтор на том же входе ----------

def snapshot(cur):
    cur.execute(f"SELECT * FROM vitrina ORDER BY {GRAIN}")
    return hashlib.md5(repr(cur.fetchall()).encode()).hexdigest()


def test_rebuild_view_is_idempotent(cur):
    """Повторное выполнение vitrina.sql на том же входе не меняет содержимое витрины."""
    before = snapshot(cur)
    cur.execute(VITRINA_SQL.read_text(encoding="utf-8"))
    assert snapshot(cur) == before


def test_ods_has_no_duplicate_transactions(cur):
    """После повторных загрузок ODS не раздувается (ключ trans_num)."""
    total = one(cur, "SELECT count(*) FROM transactions")
    uniq = one(cur, "SELECT count(DISTINCT trans_num) FROM transactions")
    assert total == uniq
    expected = os.getenv("EXPECTED_TRANSACTIONS")
    if expected:
        assert total == int(expected)
