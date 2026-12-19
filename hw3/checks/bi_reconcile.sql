-- Сверка показателей BI с SQL при одинаковых фильтрах (ДЗ3, п. 4).
-- Выполнить в БД и сравнить числа с карточками дашборда.
-- В диаграммах BI агрегация "Average of avg_amt" = среднее по группам витрины
-- (category x part_day x trans_year x trans_month), каждая группа с одинаковым весом.

-- 1) Карточки "Max of avg_amt" (фильтр: категории entertainment и food_dining)
SELECT category, MAX(avg_amt) AS max_avg_amt
FROM vitrina
WHERE category IN ('entertainment', 'food_dining')
GROUP BY category;
-- на скриншоте: entertainment = 102,56; food_dining = 86,46

-- 2) Столбчатая "Средняя сумма по категориям" - то, что показывает BI (по витрине):
SELECT category, ROUND(AVG(avg_amt), 2) AS bi_avg_of_group_avgs
FROM vitrina GROUP BY category ORDER BY 2 DESC;

-- 3) То же, посчитанное независимо по ODS (должно совпасть с п. 2 с точностью до цента):
SELECT category, ROUND(AVG(a), 2) AS avg_of_group_avgs_from_ods
FROM (
    SELECT c.category, t.part_day, t.trans_year, t.trans_month, AVG(t.amt) AS a
    FROM transactions t JOIN categories c ON c.id = t.category_id
    WHERE t.amt > 0
    GROUP BY c.category, t.part_day, t.trans_year, t.trans_month
) g
GROUP BY category ORDER BY 2 DESC;

-- 4) Столбчатая "Средняя сумма по времени суток" (то, что показывает BI):
SELECT part_day, ROUND(AVG(avg_amt), 2) AS bi_avg_of_group_avgs
FROM vitrina GROUP BY part_day ORDER BY 2 DESC;

-- 5) Для справки (в BI не используется): средний чек по всем транзакциям категории.
-- Отличается от п. 2, потому что группы разного размера входят в п. 2 с одинаковым весом.
SELECT category, ROUND(SUM(sum_amt) / SUM(cnt_trans), 2) AS avg_per_transaction
FROM vitrina GROUP BY category ORDER BY 2 DESC;
