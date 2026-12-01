-- =====================================================================
-- 06_payment_analysis.sql
-- Business questions : Which payment methods are used? How do installments work? Do payments match sales?
-- SQL techniques     : JOIN, GROUP BY, HAVING, CTE, CASE WHEN, window functions, indexes, EXPLAIN
-- Scope              : payments of delivered orders
-- =====================================================================
USE olist;

-- 1. Which payment methods are used? (share of orders and of money)
SELECT p.payment_type,
       COUNT(DISTINCT p.order_id)                              AS orders,
       ROUND(SUM(p.payment_value), 2)                          AS total_paid,
       ROUND(100 * SUM(p.payment_value) / SUM(SUM(p.payment_value)) OVER (), 1) AS paid_share_pct,
       ROUND(AVG(p.payment_value), 2)                          AS avg_payment
FROM order_payments p
JOIN orders o ON o.order_id = p.order_id
WHERE o.order_status = 'delivered'
GROUP BY p.payment_type
ORDER BY total_paid DESC;
-- Finding: credit card is used in 74,304 delivered orders and carries 78.5% of the money. Boleto (bank slip) is second with 18.0%.
-- Vouchers and debit cards together are below 4% of the money.

-- 2. Credit card installments: more installments, bigger purchases? (CASE WHEN buckets)
SELECT CASE WHEN p.payment_installments = 1  THEN '1 (paid at once)'
            WHEN p.payment_installments <= 3 THEN '2-3'
            WHEN p.payment_installments <= 6 THEN '4-6'
            WHEN p.payment_installments <= 10 THEN '7-10'
            ELSE '11+' END                                     AS installments,
       COUNT(*)                                                AS payments,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)        AS payments_pct,
       ROUND(AVG(p.payment_value), 2)                          AS avg_payment
FROM order_payments p
JOIN orders o ON o.order_id = p.order_id
WHERE o.order_status = 'delivered'
  AND p.payment_type = 'credit_card'
GROUP BY installments
ORDER BY MIN(p.payment_installments);
-- Finding: 33.2% of credit card payments are made at once and 66.8% in installments.
-- The more installments, the bigger the payment: 95.6 on average at once, 330.9 in 7-10 installments. This suggests installments are used for expensive purchases.

-- 3. Orders paid with more than one method (HAVING)
WITH methods_per_order AS (
    SELECT p.order_id,
           COUNT(DISTINCT p.payment_type) AS n_methods
    FROM order_payments p
    JOIN orders o ON o.order_id = p.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY p.order_id
    HAVING COUNT(DISTINCT p.payment_type) > 1
)
SELECT COUNT(*) AS orders_with_several_methods,
       (SELECT COUNT(*) FROM orders WHERE order_status = 'delivered') AS delivered_orders
FROM methods_per_order;
-- Finding: 2,182 orders (2.3%) were paid with more than one payment method.

-- 4. Payment mix month by month (conditional aggregation with CASE WHEN)
SELECT DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS month,
       COUNT(*)                                                                    AS payments,
       ROUND(100 * SUM(p.payment_type = 'credit_card') / COUNT(*), 1)              AS credit_card_pct,
       ROUND(100 * SUM(p.payment_type = 'boleto') / COUNT(*), 1)                   AS boleto_pct,
       ROUND(100 * SUM(p.payment_type = 'voucher') / COUNT(*), 1)                  AS voucher_pct,
       ROUND(100 * SUM(p.payment_type = 'debit_card') / COUNT(*), 1)               AS debit_card_pct
FROM order_payments p
JOIN orders o ON o.order_id = p.order_id
WHERE o.order_status = 'delivered'
  AND o.order_purchase_timestamp >= '2017-01-01'
GROUP BY month
ORDER BY month;
-- Finding: the credit card share grows from 68-72% in early 2017 to 75-77% in 2018, while boleto and voucher shrink.
-- Debit card rises from about 1% to 3.7-4.1% in Jul-Aug 2018.

-- 5. Do payments match sales? Compare what was paid with items + freight (data quality check)
WITH paid AS (
    SELECT order_id, SUM(payment_value) AS paid
    FROM order_payments
    GROUP BY order_id
),
sold AS (
    SELECT oi.order_id, SUM(oi.price + oi.freight_value) AS sold
    FROM order_items oi
    GROUP BY oi.order_id
)
SELECT COUNT(*)                                        AS orders_compared,
       SUM(ABS(paid.paid - sold.sold) <= 1)            AS matching_within_1,
       ROUND(100 * AVG(ABS(paid.paid - sold.sold) <= 1), 2) AS matching_pct,
       ROUND(SUM(paid.paid), 2)                        AS total_paid,
       ROUND(SUM(sold.sold), 2)                        AS total_sold
FROM paid
JOIN sold ON sold.order_id = paid.order_id
JOIN orders o ON o.order_id = paid.order_id
WHERE o.order_status = 'delivered';
-- Finding: payments match items plus freight (within 1 currency unit) in 99.75% of orders.
-- Total paid exceeds total sold by only 2.8k (0.02%), so the payment data is consistent with the sales data.

-- =====================================================================
-- Query optimization: indexes and EXPLAIN
-- If you run this script a second time, drop the index first (it already exists):
--   DROP INDEX idx_orders_purchase_ts ON orders;
-- =====================================================================

-- 6. Applying a function to the column prevents the use of an index (full table scan expected)
EXPLAIN
SELECT COUNT(*)
FROM orders
WHERE DATE_FORMAT(order_purchase_timestamp, '%Y-%m') = '2018-01';
-- Result: type ALL, 94,384 rows examined. Full table scan: the function on the column hides it from any index.

-- 7. The same filter written as a range, still without an index on the date
EXPLAIN
SELECT COUNT(*)
FROM orders
WHERE order_purchase_timestamp >= '2018-01-01'
  AND order_purchase_timestamp <  '2018-02-01';
-- Result: still a full table scan (type ALL), because there is no index on order_purchase_timestamp.

-- 8. Create an index on the purchase date
CREATE INDEX idx_orders_purchase_ts ON orders (order_purchase_timestamp);
-- Note: an index uses space and slows down inserts, so index only columns used often to filter or join.
-- Foreign key columns already have an index.

-- 9. The range filter again: now MySQL can use the index
EXPLAIN
SELECT COUNT(*)
FROM orders
WHERE order_purchase_timestamp >= '2018-01-01'
  AND order_purchase_timestamp <  '2018-02-01';
-- Result: type range with the new index. MySQL estimates 13,440 rows instead of 94,384, about 7 times fewer.
