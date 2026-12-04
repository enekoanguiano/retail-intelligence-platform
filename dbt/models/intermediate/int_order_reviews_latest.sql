{{ config(post_hook="create index ix_order on {{ this }} (order_id)") }}
with r as (
    select *,
           row_number() over (partition by order_id
                              order by review_answer_timestamp desc, review_id) as rn
    from {{ ref('stg_order_reviews') }}
)
select order_id, review_id, review_score, review_comment_title, review_comment_message,
       review_creation_date, review_answer_timestamp, has_comment
from r
where rn = 1