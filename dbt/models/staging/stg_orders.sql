{{ config(post_hook="create index ix_order on {{ this }} (order_id)") }}
select cast(order_id as char(32)) as order_id,
       cast(customer_id as char(32)) as customer_id,
       cast(order_status as char(20)) as order_status,
       cast(order_purchase_timestamp as datetime) as order_purchase_timestamp,
       cast(order_approved_at as datetime) as order_approved_at,
       cast(order_delivered_carrier_date as datetime) as order_delivered_carrier_date,
       cast(order_delivered_customer_date as datetime) as order_delivered_customer_date,
       cast(order_estimated_delivery_date as datetime) as order_estimated_delivery_date,
       (order_status = 'delivered' and order_delivered_customer_date is null) as delivered_without_date
from {{ source('raw','orders') }}