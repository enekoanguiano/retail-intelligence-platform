select s.seller_id, s.seller_state,
       count(distinct o.order_id) as n_orders,
       count(*) as items_sold,
       round(sum(oi.price), 2) as revenue
from {{ ref('stg_sellers') }} s
join {{ ref('stg_order_items') }} oi on oi.seller_id = s.seller_id
join {{ ref('stg_orders') }} o on o.order_id = oi.order_id
where o.order_status = 'delivered'
group by s.seller_id, s.seller_state
