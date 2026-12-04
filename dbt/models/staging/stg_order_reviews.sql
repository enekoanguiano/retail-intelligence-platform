{{ config(post_hook="create index ix_order on {{ this }} (order_id)") }}
select cast(review_id as char(32)) as review_id,
       cast(order_id as char(32)) as order_id,
       cast(review_score as unsigned) as review_score,
       review_comment_title,
       review_comment_message,
       cast(review_creation_date as datetime) as review_creation_date,
       cast(review_answer_timestamp as datetime) as review_answer_timestamp,
       (review_comment_message is not null) as has_comment
from {{ source('raw','order_reviews') }}