with g as (select * from {{ ref('stg_geolocation') }}),
coords as (
    select zip_code_prefix, avg(lat) as lat, avg(lng) as lng
    from g group by zip_code_prefix),
city as (
    select zip_code_prefix, city,
           row_number() over (partition by zip_code_prefix order by count(*) desc, city) as rn
    from g group by zip_code_prefix, city),
state as (
    select zip_code_prefix, state,
           row_number() over (partition by zip_code_prefix order by count(*) desc, state) as rn
    from g group by zip_code_prefix, state),
base as (
    select c.zip_code_prefix, c.lat, c.lng, ci.city, s.state
    from coords c
    join city ci on ci.zip_code_prefix = c.zip_code_prefix and ci.rn = 1
    join state s on s.zip_code_prefix = c.zip_code_prefix and s.rn = 1),
others as (
    select customer_zip_code_prefix as zip_code_prefix, customer_city as city, customer_state as state
    from {{ ref('stg_customers') }}
    union all
    select seller_zip_code_prefix, seller_city, seller_state
    from {{ ref('stg_sellers') }}),
missing as (
    select o.zip_code_prefix, min(o.city) as city, min(o.state) as state
    from others o
    left join base b on b.zip_code_prefix = o.zip_code_prefix
    where b.zip_code_prefix is null
    group by o.zip_code_prefix)
select zip_code_prefix, lat, lng, city, state from base
union all
select zip_code_prefix, null, null, city, state from missing