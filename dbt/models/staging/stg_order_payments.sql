{{ config(post_hook="create index ix_order on {{ this }} (order_id)") }}
select cast(order_id as char(32)) as order_id,
       cast(payment_sequential as unsigned) as payment_sequential,
       cast(payment_type as char(20)) as payment_type,
       cast(payment_installments as unsigned) as payment_installments,
       cast(payment_value as decimal(10,2)) as payment_value
from {{ source('raw','order_payments') }}