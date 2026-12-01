-- =====================================================================
-- 07_analysis_views.sql
-- Two views read by notebooks/statistical_analysis.ipynb
-- Requires: 05_delivery_analysis.sql (view v_delivered_orders)
-- =====================================================================
USE olist;

-- 1. One row per delivered order with a delivery date:
--    delivery times, review score, items value, freight, payment and customer state
CREATE OR REPLACE VIEW v_order_analysis AS
SELECT d.order_id,
       d.order_purchase_timestamp,
       d.days_to_deliver,
       d.days_late,
       d.delay_bucket,
       d.is_late,
       i.items_value,
       i.freight_value,
       r.review_score,
       p.payment_value,
       p.n_methods,
       p.payment_type,
       c.customer_state
FROM v_delivered_orders d
JOIN customers c ON c.customer_id = d.customer_id
JOIN (SELECT order_id, SUM(price) AS items_value, SUM(freight_value) AS freight_value
      FROM order_items
      GROUP BY order_id) i ON i.order_id = d.order_id
LEFT JOIN order_reviews r ON r.order_id = d.order_id
LEFT JOIN (SELECT order_id,
                  SUM(payment_value)           AS payment_value,
                  COUNT(DISTINCT payment_type) AS n_methods,
                  MIN(payment_type)            AS payment_type
           FROM order_payments
           GROUP BY order_id) p ON p.order_id = d.order_id;

-- 2. One row per delivered order and real customer (customer_unique_id)
CREATE OR REPLACE VIEW v_customer_orders AS
SELECT c.customer_unique_id,
       c.customer_state,
       o.order_id,
       o.order_purchase_timestamp,
       SUM(oi.price) AS value
FROM orders o
JOIN customers c    ON c.customer_id = o.customer_id
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_unique_id, c.customer_state, o.order_id, o.order_purchase_timestamp;
