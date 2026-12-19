
CREATE OR REPLACE VIEW vitrina AS
SELECT
    c.category,
    t.part_day,
    t.trans_year,
    t.trans_month,
    COUNT(*)                            AS cnt_trans,
    ROUND(AVG(t.amt), 2)                AS avg_amt,
    ROUND(SUM(t.amt), 2)                AS sum_amt,
    COUNT(DISTINCT t.card_id)           AS cnt_cards,
    COUNT(DISTINCT t.merchant_id)       AS cnt_merchants,
    ROUND(AVG(t.is_fraud)::numeric, 4)  AS fraud_share
FROM public.transactions t
JOIN public.categories c ON c.id = t.category_id
WHERE t.amt IS NOT NULL
  AND t.amt > 0
GROUP BY c.category, t.part_day, t.trans_year, t.trans_month;