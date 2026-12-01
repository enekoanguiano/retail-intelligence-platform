-- =====================================================================
-- 03_product_analysis.sql
-- Business questions : Which products and categories sell the most? Which ones concentrate the revenue?
-- SQL techniques     : JOIN, LEFT JOIN, GROUP BY, HAVING, CTE, window functions (RANK, SUM OVER), subqueries
-- Revenue definition : SUM(order_items.price) of delivered orders (freight not included)
-- Category name      : English translation, with the original name as fallback
-- =====================================================================
USE olist;

-- 1. Reusable view: one row per delivered order line, with the English category
CREATE OR REPLACE VIEW v_order_lines AS
SELECT oi.order_id,
       oi.order_item_id,
       oi.product_id,
       oi.seller_id,
       oi.price,
       oi.freight_value,
       COALESCE(t.product_category_name_english, p.product_category_name) AS category
FROM order_items oi
JOIN orders o   ON o.order_id = oi.order_id
JOIN products p ON p.product_id = oi.product_id
LEFT JOIN product_category_translation t ON t.product_category_name = p.product_category_name
WHERE o.order_status = 'delivered';
-- The view is reused by queries 2 to 8 below.

-- 2. Top 10 categories by revenue, with their share of the total
SELECT category,
       COUNT(*)                                              AS units_sold,
       ROUND(SUM(price), 2)                                  AS revenue,
       ROUND(100 * SUM(price) / SUM(SUM(price)) OVER (), 1)  AS revenue_share_pct
FROM v_order_lines
GROUP BY category
ORDER BY revenue DESC
LIMIT 10;
-- Finding: health_beauty (9.3%), watches_gifts (8.8%) and bed_bath_table (7.7%) lead in revenue. The top 10 categories make about 62% of the total.

-- 3. Top 10 categories by units sold, and their average price
SELECT category,
       COUNT(*)             AS units_sold,
       ROUND(AVG(price), 2) AS avg_price
FROM v_order_lines
GROUP BY category
ORDER BY units_sold DESC
LIMIT 10;
-- Finding: bed_bath_table sells the most units (10,953) at a low average price (93).
-- watches_gifts sells fewer units (5,859) but at 199 each, which puts it second in revenue.

-- 4. Pareto: how many categories make 80% of the revenue? (CTE + cumulative window)
WITH category_revenue AS (
    SELECT category, SUM(price) AS revenue
    FROM v_order_lines
    GROUP BY category
),
cumulative AS (
    SELECT category,
           revenue,
           (SUM(revenue) OVER (ORDER BY revenue DESC) - revenue) / SUM(revenue) OVER () AS share_before
    FROM category_revenue
)
SELECT SUM(share_before < 0.8)                       AS categories_for_80_pct_of_revenue,
       COUNT(*)                                      AS total_categories
FROM cumulative;
-- Finding: 18 of the 74 categories (24%) generate 80% of the revenue.

-- 5. The 3 best-selling products of each of the 5 biggest categories (RANK with PARTITION BY)
WITH product_revenue AS (
    SELECT category, product_id, COUNT(*) AS units_sold, ROUND(SUM(price), 2) AS revenue
    FROM v_order_lines
    GROUP BY category, product_id
),
top_categories AS (
    SELECT category
    FROM product_revenue
    GROUP BY category
    ORDER BY SUM(revenue) DESC
    LIMIT 5
),
ranked AS (
    SELECT pr.category, pr.product_id, pr.units_sold, pr.revenue,
           RANK() OVER (PARTITION BY pr.category ORDER BY pr.revenue DESC) AS rank_in_category
    FROM product_revenue pr
    JOIN top_categories tc ON tc.category = pr.category
)
SELECT category, rank_in_category, product_id, units_sold, revenue
FROM ranked
WHERE rank_in_category <= 3
ORDER BY category, rank_in_category;
-- Finding: bed_bath_table and watches_gifts have a clear leader product (477 units and 321 units).
-- In sports_leisure revenue is spread out: the best product earns only 9k.

-- 6. Categories with the worst customer satisfaction (HAVING: at least 100 reviewed orders)
WITH category_reviews AS (
    SELECT DISTINCT l.category, l.order_id, r.review_score
    FROM v_order_lines l
    JOIN order_reviews r ON r.order_id = l.order_id
)
SELECT category,
       COUNT(*)                     AS reviewed_orders,
       ROUND(AVG(review_score), 2)  AS avg_review_score
FROM category_reviews
GROUP BY category
HAVING COUNT(*) >= 100
ORDER BY avg_review_score ASC
LIMIT 10;
-- Finding: office_furniture is the worst rated large category (3.64 on 1,244 reviewed orders), followed by fashion_male_clothing (3.82) and audio (3.84).
-- The 10 lowest categories range from 3.64 to 4.01.

-- 7. Categories where freight weighs the most compared with the product price
SELECT category,
       COUNT(*)                                          AS units_sold,
       ROUND(100 * SUM(freight_value) / SUM(price), 1)   AS freight_pct_of_price
FROM v_order_lines
GROUP BY category
HAVING COUNT(*) >= 100
ORDER BY freight_pct_of_price DESC
LIMIT 10;
-- Finding: freight weighs the most in christmas_supplies (36.5% of the price), signaling_and_security (30.4%), electronics (29.5%) and several furniture categories (25-26%).

-- 8. Catalogue health: products that never sold, and products without a category (subqueries)
SELECT (SELECT COUNT(*) FROM products)                                            AS total_products,
       (SELECT COUNT(*) FROM products p
        WHERE NOT EXISTS (SELECT 1 FROM order_items oi WHERE oi.product_id = p.product_id)) AS never_ordered,
       (SELECT COUNT(*) FROM products WHERE product_category_name = 'unknown')    AS without_category;
-- Finding: all 32,951 products were ordered at least once, and 610 (1.9%) have no category (kept as 'unknown').
