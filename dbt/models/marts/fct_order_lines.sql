select oi.order_id, oi.order_item_id, oi.product_id, oi.seller_id, oi.price, oi.freight_value,
       coalesce(t.product_category_name_english, p.product_category_name) as category
from {{ ref('stg_order_items') }} oi
join {{ ref('stg_orders') }} o on o.order_id = oi.order_id
join {{ ref('stg_products') }} p on p.product_id = oi.product_id
left join {{ ref('stg_category_translation') }} t on t.product_category_name = p.product_category_name
where o.order_status = 'delivered'
