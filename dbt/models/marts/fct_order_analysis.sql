with i as (
    select order_id, sum(price) as items_value, sum(freight_value) as freight_value
    from {{ ref('stg_order_items') }}
    group by order_id),
p as (
    select order_id, sum(payment_value) as payment_value,
           count(distinct payment_type) as n_methods, min(payment_type) as payment_type
    from {{ ref('stg_order_payments') }}
    group by order_id)
select d.order_id, d.order_purchase_timestamp, d.days_to_deliver, d.days_late,
       d.delay_bucket, d.is_late, i.items_value, i.freight_value, r.review_score,
       p.payment_value, p.n_methods, p.payment_type, c.customer_state
from {{ ref('int_delivered_orders') }} d
join {{ ref('stg_customers') }} c on c.customer_id = d.customer_id
join i on i.order_id = d.order_id
left join {{ ref('int_order_reviews_latest') }} r on r.order_id = d.order_id
left join p on p.order_id = d.order_id
