{{ config(post_hook="create index ix_seller on {{ this }} (seller_id)") }}
select cast(seller_id as char(32)) as seller_id,
       cast(seller_zip_code_prefix as unsigned) as seller_zip_code_prefix,
       cast(seller_city as char(60)) as seller_city,
       cast(seller_state as char(2)) as seller_state
from {{ source('raw','sellers') }}