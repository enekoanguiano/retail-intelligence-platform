{{ config(post_hook="create index ix_customer on {{ this }} (customer_id)") }}
select cast(customer_id as char(32)) as customer_id,
       cast(customer_unique_id as char(32)) as customer_unique_id,
       cast(customer_zip_code_prefix as unsigned) as customer_zip_code_prefix,
       cast(customer_city as char(60)) as customer_city,
       cast(customer_state as char(2)) as customer_state
from {{ source('raw','customers') }}