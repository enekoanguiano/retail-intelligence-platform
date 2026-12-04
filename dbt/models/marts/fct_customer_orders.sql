select c.customer_unique_id, c.customer_state, o.order_id, o.order_purchase_timestamp,
       sum(oi.price) as value
from {{ ref('stg_orders') }} o
join {{ ref('stg_customers') }} c on c.customer_id = o.customer_id
join {{ ref('stg_order_items') }} oi on oi.order_id = o.order_id
where o.order_status = 'delivered'
group by c.customer_unique_id, c.customer_state, o.order_id, o.order_purchase_timestamp
