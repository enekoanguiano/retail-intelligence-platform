{{ config(post_hook="create index ix_product on {{ this }} (product_id)") }}
select cast(product_id as char(32)) as product_id,
       cast(coalesce(product_category_name,'unknown') as char(60)) as product_category_name,
       cast(product_name_lenght as unsigned) as product_name_lenght,
       cast(product_description_lenght as unsigned) as product_description_lenght,
       cast(product_photos_qty as unsigned) as product_photos_qty,
       cast(product_weight_g as unsigned) as product_weight_g,
       cast(product_length_cm as unsigned) as product_length_cm,
       cast(product_height_cm as unsigned) as product_height_cm,
       cast(product_width_cm as unsigned) as product_width_cm
from {{ source('raw','products') }}