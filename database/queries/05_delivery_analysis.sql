-- =====================================================================
-- 05_delivery_analysis.sql
-- Business questions : How long does a delivery take? How many orders arrive late? How do delays affect reviews?
-- SQL techniques     : views, DATEDIFF / date functions, CASE WHEN, LEFT JOIN, GROUP BY, HAVING, window functions
-- Scope              : delivered orders with a real delivery date (8 delivered orders have none and are excluded)
-- Late order         : delivered after the estimated delivery date
-- =====================================================================
USE olist;

-- 1. Reusable view: one row per delivered order, with delivery times and delay bucket
CREATE OR REPLACE VIEW v_delivered_orders AS
SELECT o.order_id,
       o.customer_id,
       o.order_purchase_timestamp,
       DATEDIFF(o.order_delivered_customer_date, o.order_purchase_timestamp)   AS days_to_deliver,
       DATEDIFF(o.order_estimated_delivery_date, o.order_purchase_timestamp)   AS days_estimated,
       DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) AS days_late,
       CASE WHEN o.order_delivered_customer_date <= o.order_estimated_delivery_date THEN 'on time or early'
            WHEN DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) <= 3 THEN '1-3 days late'
            WHEN DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) <= 7 THEN '4-7 days late'
            ELSE '8+ days late' END                                            AS delay_bucket,
       o.order_delivered_customer_date > o.order_estimated_delivery_date       AS is_late
FROM orders o
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL;
-- The view is reused by queries 2 to 7 below.

-- 2. How long does a delivery take, and how long was promised?
SELECT COUNT(*)                          AS delivered_orders,
       ROUND(AVG(days_to_deliver), 1)    AS avg_days_to_deliver,
       ROUND(AVG(days_estimated), 1)     AS avg_days_promised,
       MIN(days_to_deliver)              AS fastest,
       MAX(days_to_deliver)              AS slowest
FROM v_delivered_orders;
-- Finding: deliveries take 12.5 days on average, while the estimated time promised to customers is 24.4 days.
-- The estimate is very conservative. The slowest delivery took 210 days.

-- 3. How many orders arrive late?
SELECT COUNT(*)                      AS delivered_orders,
       SUM(is_late)                  AS late_orders,
       ROUND(100 * AVG(is_late), 2)  AS late_pct
FROM v_delivered_orders;
-- Finding: 8.11% of delivered orders (7,826 of 96,470) arrive after the estimated date.

-- 4. Distribution of delays (CASE WHEN buckets + share with a window function)
SELECT delay_bucket,
       COUNT(*)                                       AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS orders_pct
FROM v_delivered_orders
GROUP BY delay_bucket
ORDER BY MIN(days_late);
-- Finding: 91.9% arrive on time or early. 2.97% of all orders arrive 8 or more days late.

-- 5. Late rate month by month (is there a trend or a peak?)
SELECT DATE_FORMAT(order_purchase_timestamp, '%Y-%m') AS month,
       COUNT(*)                                       AS delivered_orders,
       ROUND(100 * AVG(is_late), 1)                   AS late_pct,
       ROUND(AVG(days_to_deliver), 1)                 AS avg_days_to_deliver
FROM v_delivered_orders
WHERE order_purchase_timestamp >= '2017-01-01'
GROUP BY month
ORDER BY month;
-- Finding: the late rate is not stable. It jumps to 14.3% in Nov-2017 (Black Friday volume), reaches 16.0% in Feb-2018 and 21.4% in Mar-2018, then falls to 1.4% in Jun-2018.
-- High order volume and late deliveries seem related, but this query alone does not prove it.

-- 6. States with the highest late rate (HAVING: at least 300 orders)
SELECT c.customer_state,
       COUNT(*)                       AS delivered_orders,
       ROUND(100 * AVG(d.is_late), 1) AS late_pct,
       ROUND(AVG(d.days_to_deliver), 1) AS avg_days_to_deliver
FROM v_delivered_orders d
JOIN customers c ON c.customer_id = d.customer_id
GROUP BY c.customer_state
HAVING COUNT(*) >= 300
ORDER BY late_pct DESC
LIMIT 10;
-- Finding: the worst states are in the north-east: AL (23.9% late, 24.5 days to deliver), MA (19.7%) and PI (16.0%). RJ, a large market, has 13.5%.

-- 7. How do delays affect the review score? (LEFT JOIN with reviews)
SELECT d.delay_bucket,
       COUNT(*)                          AS orders,
       COUNT(r.review_score)             AS reviewed_orders,
       ROUND(AVG(r.review_score), 2)     AS avg_review_score,
       ROUND(100 * AVG(r.review_score <= 2), 1) AS bad_review_pct
FROM v_delivered_orders d
LEFT JOIN order_reviews r ON r.order_id = d.order_id
GROUP BY d.delay_bucket
ORDER BY MIN(d.days_late);
-- Finding: delays strongly hurt reviews. On-time orders average 4.29 stars (9.2% bad reviews) and 1-3 days late average 3.59.
-- 4-7 days late drops to 2.10 (67.7% bad reviews) and 8+ days late to 1.70 (79.3%). Satisfaction collapses after more than 3 days of delay.

-- 8. What happens to all orders? Share of each order status
SELECT order_status,
       COUNT(*)                                          AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)  AS orders_pct
FROM orders
GROUP BY order_status
ORDER BY orders DESC;
-- Finding: 97.0% of orders are delivered. Canceled (0.63%) and unavailable (0.61%) orders are marginal.
