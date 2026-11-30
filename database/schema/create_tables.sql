USE olist;

-- Se borran en orden inverso a las dependencias, para poder repetir el script
DROP TABLE IF EXISTS order_reviews, order_payments, order_items, orders,
                     products, product_category_translation,
                     sellers, customers, geolocation;

CREATE TABLE geolocation (
    geolocation_zip_code_prefix INT UNSIGNED NOT NULL,
    lat   DOUBLE NULL,
    lng   DOUBLE NULL,
    city  VARCHAR(60) NOT NULL,
    state CHAR(2)     NOT NULL,
    PRIMARY KEY (geolocation_zip_code_prefix)
);

CREATE TABLE product_category_translation (
    product_category_name         VARCHAR(60) NOT NULL,
    product_category_name_english VARCHAR(60) NOT NULL,
    PRIMARY KEY (product_category_name)
);

CREATE TABLE customers (
    customer_id              CHAR(32)     NOT NULL,
    customer_unique_id       CHAR(32)     NOT NULL,
    customer_zip_code_prefix INT UNSIGNED NOT NULL,
    customer_city            VARCHAR(60)  NOT NULL,
    customer_state           CHAR(2)      NOT NULL,
    PRIMARY KEY (customer_id),
    INDEX idx_customers_unique (customer_unique_id),
    FOREIGN KEY (customer_zip_code_prefix) REFERENCES geolocation (geolocation_zip_code_prefix)
);

CREATE TABLE sellers (
    seller_id              CHAR(32)     NOT NULL,
    seller_zip_code_prefix INT UNSIGNED NOT NULL,
    seller_city            VARCHAR(60)  NOT NULL,
    seller_state           CHAR(2)      NOT NULL,
    PRIMARY KEY (seller_id),
    FOREIGN KEY (seller_zip_code_prefix) REFERENCES geolocation (geolocation_zip_code_prefix)
);

CREATE TABLE products (
    product_id                 CHAR(32)    NOT NULL,
    product_category_name      VARCHAR(60) NOT NULL,
    product_name_lenght        SMALLINT UNSIGNED NULL,
    product_description_lenght SMALLINT UNSIGNED NULL,
    product_photos_qty         TINYINT UNSIGNED  NULL,
    product_weight_g           INT UNSIGNED NULL,
    product_length_cm          SMALLINT UNSIGNED NULL,
    product_height_cm          SMALLINT UNSIGNED NULL,
    product_width_cm           SMALLINT UNSIGNED NULL,
    PRIMARY KEY (product_id),
    FOREIGN KEY (product_category_name) REFERENCES product_category_translation (product_category_name)
);

CREATE TABLE orders (
    order_id                       CHAR(32)    NOT NULL,
    customer_id                    CHAR(32)    NOT NULL,
    order_status                   VARCHAR(20) NOT NULL,
    order_purchase_timestamp       DATETIME    NOT NULL,
    order_approved_at              DATETIME    NULL,
    order_delivered_carrier_date   DATETIME    NULL,
    order_delivered_customer_date  DATETIME    NULL,
    order_estimated_delivery_date  DATETIME    NOT NULL,
    delivered_without_date         BOOLEAN     NOT NULL,
    PRIMARY KEY (order_id),
    FOREIGN KEY (customer_id) REFERENCES customers (customer_id)
);

CREATE TABLE order_items (
    order_id            CHAR(32)      NOT NULL,
    order_item_id       TINYINT UNSIGNED NOT NULL,
    product_id          CHAR(32)      NOT NULL,
    seller_id           CHAR(32)      NOT NULL,
    shipping_limit_date DATETIME      NOT NULL,
    price               DECIMAL(10,2) NOT NULL,
    freight_value       DECIMAL(10,2) NOT NULL,
    PRIMARY KEY (order_id, order_item_id),
    FOREIGN KEY (order_id)   REFERENCES orders   (order_id),
    FOREIGN KEY (product_id) REFERENCES products (product_id),
    FOREIGN KEY (seller_id)  REFERENCES sellers  (seller_id)
);

CREATE TABLE order_payments (
    order_id             CHAR(32)      NOT NULL,
    payment_sequential   TINYINT UNSIGNED NOT NULL,
    payment_type         VARCHAR(20)   NOT NULL,
    payment_installments TINYINT UNSIGNED NOT NULL,
    payment_value        DECIMAL(10,2) NOT NULL,
    PRIMARY KEY (order_id, payment_sequential),
    FOREIGN KEY (order_id) REFERENCES orders (order_id)
);

CREATE TABLE order_reviews (
    order_id                CHAR(32)     NOT NULL,
    review_id               CHAR(32)     NOT NULL,
    review_score            TINYINT UNSIGNED NOT NULL,
    review_comment_title    VARCHAR(100) NULL,
    review_comment_message  TEXT         NULL,
    review_creation_date    DATETIME     NOT NULL,
    review_answer_timestamp DATETIME     NOT NULL,
    has_comment             BOOLEAN      NOT NULL,
    PRIMARY KEY (order_id),
    INDEX idx_reviews_review_id (review_id),
    FOREIGN KEY (order_id) REFERENCES orders (order_id)
);