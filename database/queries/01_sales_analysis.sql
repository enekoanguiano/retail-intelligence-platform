-- =====================================================================
-- 01_sales_analysis.sql
-- Business questions : How do sales evolve month by month? When does the business grow the most?
-- SQL techniques     : JOIN, GROUP BY, views, CTE, window functions (LAG, SUM OVER), date functions
-- Revenue definition : SUM(order_items.price) of delivered orders (freight not included)
-- Requires           : tables created and loaded (create_tables.sql + load_data.py)
-- =====================================================================
USE olist;

-- 1. Reusable view with monthly sales
CREATE OR REPLACE VIEW v_monthly_sales AS
SELECT DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m')     AS month,
       COUNT(DISTINCT o.order_id)                           AS n_orders,
       ROUND(SUM(oi.price), 2)                              AS revenue,
       ROUND(SUM(oi.price) / COUNT(DISTINCT o.order_id), 2) AS avg_order_value
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.order_status = 'delivered'
GROUP BY month;
-- The view is reused by queries 2 to 6 below.

-- 2. How do sales evolve month by month?
SELECT month, n_orders, revenue, avg_order_value
FROM v_monthly_sales
ORDER BY month;
-- Finding: sales grow strongly during 2017, from 750 orders in Jan-2017 to more than 4,000 per month by autumn.
-- Nov-2017 is the peak: 7,289 orders and 988k revenue (Black Friday). In 2018 sales flatten at 6,000-7,000 orders and 830-980k per month.
-- Average order value stays stable (125-150), so growth comes from the number of orders, not from bigger orders.
-- Data quality note: Sep-2016 and Dec-2016 have 1 order each and Nov-2016 has none. Data ends in Aug-2018.

-- 3. Month-over-month growth (window function LAG)
-- Growth is only calculated when the previous row is the previous calendar month.
SELECT month,
       revenue,
       LAG(revenue) OVER w AS previous_month,
       CASE WHEN PERIOD_DIFF(REPLACE(month, '-', ''), REPLACE(LAG(month) OVER w, '-', '')) = 1
            THEN ROUND((revenue - LAG(revenue) OVER w) / LAG(revenue) OVER w * 100, 1)
       END AS growth_pct
FROM v_monthly_sales
WINDOW w AS (ORDER BY month)
ORDER BY month;
-- Finding: reliable growth starts in Feb-2017 (+109%). Dec-2016 is empty because Nov-2016 has no data.
-- Oct-2016 (+29,777%) and Jan-2017 (+1,025,573%) are meaningless: the previous month had almost no sales.
-- After the Nov-2017 peak revenue falls 26% in Dec-2017. From Feb-2018 monthly growth stays between -12% and +15%.

-- 4. Cumulative revenue (window function SUM OVER)
SELECT month,
       revenue,
       ROUND(SUM(revenue) OVER (ORDER BY month), 2) AS cumulative_revenue
FROM v_monthly_sales
ORDER BY month;
-- Finding: cumulative revenue reaches about 13.2M by Aug-2018. 2017 alone accounts for 6.0M, about 45% of the total.

-- 5. The 5 months with the highest growth (CTE)
-- Months before 2017-02 are excluded: the base is too small to compare.
WITH growth AS (
    SELECT month,
           revenue,
           ROUND((revenue - LAG(revenue) OVER (ORDER BY month))
                 / LAG(revenue) OVER (ORDER BY month) * 100, 1) AS growth_pct
    FROM v_monthly_sales
)
SELECT month, revenue, growth_pct
FROM growth
WHERE month >= '2017-02'
ORDER BY growth_pct DESC
LIMIT 5;
-- Finding: the strongest growth months are Feb-2017 (+109%), Mar-2017 (+53%), Nov-2017 (+52%), May-2017 (+44%) and Jan-2018 (+27%).
-- The sharpest drops are Dec-2017 (-26%) and Jun-2017 (-14%). Months before Feb-2017 are excluded because the base is too small.

-- 6. Year-over-year growth: 2018 against the same month of 2017 (self join + date functions)
SELECT cur.month,
       cur.revenue,
       prev.revenue AS same_month_last_year,
       ROUND((cur.revenue - prev.revenue) / prev.revenue * 100, 1) AS yoy_pct
FROM v_monthly_sales cur
JOIN v_monthly_sales prev
  ON prev.month = DATE_FORMAT(DATE_SUB(CONCAT(cur.month, '-01'), INTERVAL 1 YEAR), '%Y-%m')
WHERE cur.month >= '2018-01'
ORDER BY cur.month;
-- Finding: every month of 2018 is above the same month of 2017, but the gap shrinks: +727% in Jan, about +100% in May-Jun and +51% in Aug.
-- Early 2018 comparisons are inflated by the small 2017 base.

-- 7. Sales by day of the week
SELECT DAYNAME(o.order_purchase_timestamp)                  AS day_name,
       COUNT(DISTINCT o.order_id)                           AS n_orders,
       ROUND(SUM(oi.price), 2)                              AS revenue,
       ROUND(100 * COUNT(DISTINCT o.order_id)
             / SUM(COUNT(DISTINCT o.order_id)) OVER (), 1)  AS orders_share_pct
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.order_status = 'delivered'
GROUP BY DAYOFWEEK(o.order_purchase_timestamp), day_name
ORDER BY DAYOFWEEK(o.order_purchase_timestamp);
-- Finding: orders peak on Monday (16.3%) and Tuesday (16.1%) and fall at the weekend (Saturday 10.9%, Sunday 12.1%).
-- Customers buy mostly on working days.
