select customer_unique_id,
       count(*) as n_orders,
       round(sum(value), 2) as revenue,
       min(order_purchase_timestamp) as first_order,
       max(order_purchase_timestamp) as last_order
from {{ ref('fct_customer_orders') }}
group by customer_unique_id
