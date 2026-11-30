USE olist;

-- 1. Filas por tabla (esperado: las que cargó load_data.py)
SELECT 'geolocation' AS tabla, COUNT(*) AS filas FROM geolocation
UNION ALL SELECT 'product_category_translation', COUNT(*) FROM product_category_translation
UNION ALL SELECT 'customers', COUNT(*) FROM customers
UNION ALL SELECT 'sellers', COUNT(*) FROM sellers
UNION ALL SELECT 'products', COUNT(*) FROM products
UNION ALL SELECT 'orders', COUNT(*) FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL SELECT 'order_payments', COUNT(*) FROM order_payments
UNION ALL SELECT 'order_reviews', COUNT(*) FROM order_reviews;

-- 2. Claves foráneas definidas (esperado: 11)
SELECT table_name, column_name, referenced_table_name, referenced_column_name
FROM information_schema.key_column_usage
WHERE table_schema = 'olist' AND referenced_table_name IS NOT NULL;

-- 3. Nulos esperados en orders (fechas que dependen del estado del pedido)
SELECT SUM(order_approved_at IS NULL)              AS sin_aprobar,       -- esperado: 160
       SUM(order_delivered_carrier_date IS NULL)   AS sin_transportista, -- esperado: 1783
       SUM(order_delivered_customer_date IS NULL)  AS sin_entrega        -- esperado: 2965
FROM orders;

-- 4. Las uniones no pierden ni duplican filas (esperado: 112650)
SELECT COUNT(*) AS lineas_unidas
FROM order_items oi
JOIN orders o   ON o.order_id = oi.order_id
JOIN products p ON p.product_id = oi.product_id
JOIN sellers s  ON s.seller_id = oi.seller_id;

-- 5. Consulta de negocio: ventas por mes (solo pedidos entregados)
SELECT DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS mes,
       COUNT(DISTINCT o.order_id)                       AS pedidos,
       ROUND(SUM(oi.price), 2)                          AS ventas
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.order_status = 'delivered'
GROUP BY mes
ORDER BY mes;