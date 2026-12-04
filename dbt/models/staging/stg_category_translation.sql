select cast(product_category_name as char(60)) as product_category_name,
       cast(product_category_name_english as char(60)) as product_category_name_english
from {{ source('raw','category_translation') }}
union all select 'pc_gamer', 'pc_gamer'
union all select 'portateis_cozinha_e_preparadores_de_alimentos', 'portable_kitchen_food_preparers'
union all select 'unknown', 'unknown'