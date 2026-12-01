-- =====================================================================
-- 02_customer_analysis.sql
-- Business questions : How many customers buy? How many come back? Who are the best customers?
-- SQL techniques     : JOIN, GROUP BY, HAVING, views, subqueries, CTE, window functions, CASE WHEN
-- Important          : customer_id changes with every order. A real customer is customer_unique_id.
-- Revenue definition : SUM(order_items.price) of delivered orders (freight not included)
-- =====================================================================
USE olist;

-- 1. Reusable view: one row per real customer
CREATE OR REPLACE VIEW v_customer_summary AS
SELECT c.customer_unique_id,
       COUNT(DISTINCT o.order_id)        AS n_orders,
       ROUND(SUM(oi.price), 2)           AS revenue,
       MIN(o.order_purchase_timestamp)   AS first_order,
       MAX(o.order_purchase_timestamp)   AS last_order
FROM customers c
JOIN orders o       ON o.customer_id = c.customer_id
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_unique_id;
-- The view is reused by queries 3 to 6 below.

-- 2. How many customers buy? (customer_id vs customer_unique_id)
SELECT COUNT(DISTINCT c.customer_id)        AS customer_ids,
       COUNT(DISTINCT c.customer_unique_id) AS unique_customers,
       COUNT(DISTINCT o.order_id)           AS delivered_orders
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
WHERE o.order_status = 'delivered';
-- Finding: 96,478 delivered orders were placed by only 93,358 real customers, so 3,120 orders come from customers who came back.
-- customer_id is new for every order: counting it would hide all repeat buyers.

-- 3. How many orders does each customer place? (CASE WHEN + share with window function)
SELECT CASE WHEN n_orders = 1 THEN '1 order'
            WHEN n_orders = 2 THEN '2 orders'
            ELSE '3 or more orders' END AS customer_type,
       COUNT(*)                         AS customers,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS customers_pct
FROM v_customer_summary
GROUP BY customer_type
ORDER BY MIN(n_orders);
-- Finding: 97.00% of customers bought only once, 2.76% bought twice and 0.24% bought three or more times.

-- 4. Repeat purchase rate (subquery)
SELECT ROUND(100 * (SELECT COUNT(*) FROM v_customer_summary WHERE n_orders > 1)
                 / (SELECT COUNT(*) FROM v_customer_summary), 2) AS repeat_customers_pct;
-- Finding: only 3.00% of customers ever come back to buy again.

-- 5. Revenue of repeat customers against one-time customers
SELECT CASE WHEN n_orders > 1 THEN 'repeat customers' ELSE 'one-time customers' END AS customer_type,
       COUNT(*)                                                AS customers,
       ROUND(SUM(revenue), 2)                                  AS revenue,
       ROUND(100 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 1) AS revenue_pct,
       ROUND(AVG(revenue), 2)                                  AS avg_revenue_per_customer
FROM v_customer_summary
GROUP BY customer_type;
-- Finding: repeat customers are 3% of customers but 5.5% of revenue. Each one spends about 260 against 138 for a one-time customer (almost double).

-- 6. Top 10 customers by revenue (RANK)
SELECT customer_unique_id,
       n_orders,
       revenue,
       RANK() OVER (ORDER BY revenue DESC) AS revenue_rank
FROM v_customer_summary
ORDER BY revenue DESC
LIMIT 10;
-- Finding: the best customer spent 13,440 in a single order. Most of the top 10 are one-order buyers with a very expensive purchase, not loyal customers.

-- 7. Retention by cohort: of the customers whose first purchase was in a month, how many bought again?
WITH customer_orders AS (
    SELECT c.customer_unique_id, o.order_purchase_timestamp AS purchased_at
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
),
first_purchase AS (
    SELECT customer_unique_id, MIN(purchased_at) AS first_at
    FROM customer_orders
    GROUP BY customer_unique_id
)
SELECT DATE_FORMAT(f.first_at, '%Y-%m')                AS cohort_month,
       COUNT(DISTINCT f.customer_unique_id)            AS customers,
       COUNT(DISTINCT CASE WHEN co.purchased_at > f.first_at
                           THEN f.customer_unique_id END) AS returned,
       ROUND(100 * COUNT(DISTINCT CASE WHEN co.purchased_at > f.first_at
                                       THEN f.customer_unique_id END)
             / COUNT(DISTINCT f.customer_unique_id), 2) AS return_rate_pct
FROM first_purchase f
JOIN customer_orders co ON co.customer_unique_id = f.customer_unique_id
WHERE f.first_at >= '2017-01-01' AND f.first_at < '2018-03-01'
GROUP BY cohort_month
ORDER BY cohort_month;
-- Finding: the return rate is low in every cohort: 3.9-5.0% for the cohorts from Feb to Sep 2017 and 6.7% for Jan-2017.
-- The Nov-2017 cohort (7,060 customers, Black Friday) is the largest but one of the least loyal (2.86%).
-- Later cohorts have had less time to return, so their rates are not fully comparable with older ones.

-- 8. How long do repeat customers take to buy again? (LAG partitioned by customer)
WITH ordered AS (
    SELECT c.customer_unique_id,
           o.order_purchase_timestamp AS purchased_at,
           LAG(o.order_purchase_timestamp) OVER (PARTITION BY c.customer_unique_id
                                                 ORDER BY o.order_purchase_timestamp) AS previous_at
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
)
SELECT COUNT(*)                                       AS repeat_orders,
       ROUND(AVG(DATEDIFF(purchased_at, previous_at)), 1) AS avg_days_between_orders,
       SUM(DATEDIFF(purchased_at, previous_at) <= 30)     AS within_30_days,
       SUM(DATEDIFF(purchased_at, previous_at) > 180)     AS after_180_days
FROM ordered
WHERE previous_at IS NOT NULL;
-- Finding: customers who return take 79 days on average. Half of the returns (1,568 of 3,120) happen within 30 days and 509 happen after more than 180 days.

-- 9. Customers and revenue by state: the 10 largest (JOIN + HAVING)
SELECT c.customer_state,
       COUNT(DISTINCT c.customer_unique_id)                  AS customers,
       ROUND(SUM(oi.price), 2)                               AS revenue,
       ROUND(100 * SUM(oi.price) / SUM(SUM(oi.price)) OVER (), 1) AS revenue_pct
FROM customers c
JOIN orders o       ON o.customer_id = c.customer_id
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_state
HAVING COUNT(DISTINCT c.customer_unique_id) >= 100
ORDER BY revenue DESC
LIMIT 10;
-- Finding: Sao Paulo state (SP) has 39,156 customers and 38.4% of revenue. SP, RJ and MG together concentrate 63.5% of revenue.
