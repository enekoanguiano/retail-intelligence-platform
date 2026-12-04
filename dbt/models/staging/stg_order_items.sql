{{ config(post_hook="create index ix_order on {{ this }} (order_id)") }}
select cast(order_id as char(32)) as order_id,
       cast(order_item_id as unsigned) as order_item_id,
       cast(product_id as char(32)) as product_id,
       cast(seller_id as char(32)) as seller_id,
       cast(shipping_limit_date as datetime) as shipping_limit_date,
       cast(price as decimal(10,2)) as price,
       cast(freight_value as decimal(10,2)) as freight_value
from {{ source('raw','order_items') }}