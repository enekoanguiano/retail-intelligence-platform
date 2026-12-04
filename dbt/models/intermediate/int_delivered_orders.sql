{{ config(post_hook="create index ix_order on {{ this }} (order_id)") }}
select order_id,
       customer_id,
       order_purchase_timestamp,
       datediff(order_delivered_customer_date, order_purchase_timestamp) as days_to_deliver,
       datediff(order_estimated_delivery_date, order_purchase_timestamp) as days_estimated,
       datediff(order_delivered_customer_date, order_estimated_delivery_date) as days_late,
       case when order_delivered_customer_date <= order_estimated_delivery_date then 'on time or early'
            when datediff(order_delivered_customer_date, order_estimated_delivery_date) <= 3 then '1-3 days late'
            when datediff(order_delivered_customer_date, order_estimated_delivery_date) <= 7 then '4-7 days late'
            else '8+ days late' end as delay_bucket,
       order_delivered_customer_date > order_estimated_delivery_date as is_late
from {{ ref('stg_orders') }}
where order_status = 'delivered'
  and order_delivered_customer_date is not null