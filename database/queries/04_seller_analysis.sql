-- =====================================================================
-- 04_seller_analysis.sql
-- Business questions : Which sellers perform best? How concentrated is the revenue? Who delivers late?
-- SQL techniques     : JOIN, GROUP BY, HAVING, views, CTE, window functions (RANK, NTILE, SUM OVER), CASE WHEN
-- Revenue definition : SUM(order_items.price) of delivered orders (freight not included)
-- =====================================================================
USE olist;

-- 1. Reusable view: one row per seller
CREATE OR REPLACE VIEW v_seller_performance AS
SELECT s.seller_id,
       s.seller_state,
       COUNT(DISTINCT o.order_id) AS n_orders,
       COUNT(*)                   AS items_sold,
       ROUND(SUM(oi.price), 2)    AS revenue
FROM sellers s
JOIN order_items oi ON oi.seller_id = s.seller_id
JOIN orders o       ON o.order_id = oi.order_id
WHERE o.order_status = 'delivered'
GROUP BY s.seller_id, s.seller_state;
-- The view is reused by queries 2 to 5 below.

-- 2. Top 10 sellers by revenue (RANK + share of the total)
SELECT seller_id,
       seller_state,
       n_orders,
       revenue,
       RANK() OVER (ORDER BY revenue DESC)                  AS revenue_rank,
       ROUND(100 * revenue / SUM(revenue) OVER (), 2)       AS revenue_share_pct
FROM v_seller_performance
ORDER BY revenue DESC
LIMIT 10;
-- Finding: the biggest seller earns 227k (1.7% of revenue). No single seller dominates: the top 10 together make about 13%. Nine of them are in SP.

-- 3. How concentrated is the revenue? Share of revenue by decile of sellers (NTILE)
WITH deciles AS (
    SELECT seller_id, revenue,
           NTILE(10) OVER (ORDER BY revenue DESC) AS decile
    FROM v_seller_performance
)
SELECT decile,
       COUNT(*)                                          AS sellers,
       ROUND(SUM(revenue), 2)                            AS revenue,
       ROUND(100 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 1) AS revenue_share_pct
FROM deciles
GROUP BY decile
ORDER BY decile;
-- Finding: strong concentration. The top 10% of sellers (297) make 67.1% of revenue and the top 20% make 82.3%.
-- The bottom 50% of sellers make only 3.3%.

-- 4. Sellers by size (CASE WHEN on number of orders)
SELECT CASE WHEN n_orders < 10  THEN '1-9 orders'
            WHEN n_orders < 100 THEN '10-99 orders'
            ELSE '100+ orders' END                      AS seller_size,
       COUNT(*)                                          AS sellers,
       ROUND(SUM(revenue), 2)                            AS revenue,
       ROUND(100 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 1) AS revenue_share_pct
FROM v_seller_performance
GROUP BY seller_size
ORDER BY MIN(n_orders);
-- Finding: 210 sellers with 100+ orders (7% of sellers) make 51.9% of revenue, while 1,732 sellers with fewer than 10 orders (58%) make only 9.2%.

-- 5. Sellers and revenue by state: the 10 biggest
SELECT seller_state,
       COUNT(*)                                          AS sellers,
       ROUND(SUM(revenue), 2)                            AS revenue,
       ROUND(100 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 1) AS revenue_share_pct
FROM v_seller_performance
GROUP BY seller_state
ORDER BY revenue DESC
LIMIT 10;
-- Finding: SP has 1,769 of the 2,970 sellers (60%) and 64.4% of revenue. The next states are PR (9.3%) and MG (7.4%).

-- 6. Best and worst rated sellers (HAVING: at least 100 reviewed orders)
WITH seller_reviews AS (
    SELECT DISTINCT oi.seller_id, oi.order_id, r.review_score
    FROM order_items oi
    JOIN orders o        ON o.order_id = oi.order_id
    JOIN order_reviews r ON r.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
),
seller_scores AS (
    SELECT seller_id,
           COUNT(*)                    AS reviewed_orders,
           ROUND(AVG(review_score), 2) AS avg_review_score
    FROM seller_reviews
    GROUP BY seller_id
    HAVING COUNT(*) >= 100
)
(SELECT 'best' AS group_name, seller_id, reviewed_orders, avg_review_score
 FROM seller_scores ORDER BY avg_review_score DESC LIMIT 5)
UNION ALL
(SELECT 'worst', seller_id, reviewed_orders, avg_review_score
 FROM seller_scores ORDER BY avg_review_score ASC LIMIT 5);
-- Finding: among sellers with at least 100 reviewed orders, scores range from 2.39 to 4.64.
-- The worst seller (2.39) is also in the late-delivery list of query 7 (22.2% late).

-- 7. Sellers who deliver late the most (HAVING: at least 50 delivered orders)
SELECT oi.seller_id,
       COUNT(DISTINCT o.order_id)                                   AS delivered_orders,
       ROUND(100 * COUNT(DISTINCT CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date
                                       THEN o.order_id END)
             / COUNT(DISTINCT o.order_id), 1)                       AS late_pct
FROM order_items oi
JOIN orders o ON o.order_id = oi.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY oi.seller_id
HAVING COUNT(DISTINCT o.order_id) >= 50
ORDER BY late_pct DESC
LIMIT 10;
-- Finding: the worst sellers deliver late in 21-30% of their orders, against 8.1% for the whole marketplace (see 05_delivery_analysis.sql).
