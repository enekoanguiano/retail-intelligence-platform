with dedup as (select distinct * from {{ source('raw','geolocation') }})
select cast(geolocation_zip_code_prefix as unsigned) as zip_code_prefix,
       cast(geolocation_lat as double) as lat,
       cast(geolocation_lng as double) as lng,
       cast({{ clean_city('geolocation_city') }} as char(60)) as city,
       cast(geolocation_state as char(2)) as state
from dedup