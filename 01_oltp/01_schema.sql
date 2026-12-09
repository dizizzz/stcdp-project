DROP TABLE IF EXISTS order_reviews, order_payments, order_items,
                     orders, products, categories, customers,
                     sellers, geolocation CASCADE;

CREATE TABLE sellers (
    seller_id             TEXT PRIMARY KEY,
    seller_company_name   TEXT,
    seller_contact_name   TEXT,
    seller_contact_gender TEXT,
    seller_contact_age    INT,
    seller_zip_code_prefix TEXT,
    seller_city           TEXT,
    seller_state          CHAR(2)
);

CREATE TABLE geolocation (
    zip_code_prefix   TEXT,
    geolocation_lat   NUMERIC(10,6),
    geolocation_lng   NUMERIC(10,6),
    geolocation_city  TEXT,
    geolocation_state CHAR(2)
);

CREATE TABLE customers (
    customer_id              TEXT PRIMARY KEY,
    customer_unique_id       TEXT NOT NULL,
    customer_name            TEXT,
    customer_gender          TEXT,
    customer_age             INT,
    customer_zip_code_prefix TEXT,
    customer_city            TEXT,
    customer_state           CHAR(2),
    customer_segment         TEXT
);

CREATE TABLE categories (
    category_id   INT PRIMARY KEY,
    category_name TEXT NOT NULL UNIQUE,
    parent_id     INT REFERENCES categories(category_id)
);

CREATE TABLE products (
    product_id            TEXT PRIMARY KEY,
    product_category_name TEXT,
    category_id           INT REFERENCES categories(category_id),
    product_name          TEXT,
    product_brand         TEXT,
    product_weight_g      INT,
    product_length_cm     INT,
    product_height_cm     INT,
    product_width_cm      INT,
    cost                  NUMERIC(12,2),
    price                 NUMERIC(12,2) CHECK (price >= 0)
);

CREATE TABLE orders (
    order_id                      TEXT PRIMARY KEY,
    customer_id                   TEXT NOT NULL REFERENCES customers(customer_id),
    order_status                  TEXT,
    order_purchase_timestamp      TIMESTAMP,
    order_approved_at             TIMESTAMP,
    order_delivered_carrier_date  TIMESTAMP,
    order_delivered_customer_date TIMESTAMP,
    order_estimated_delivery_date TIMESTAMP
);

CREATE TABLE order_items (
    order_id            TEXT NOT NULL REFERENCES orders(order_id),
    order_item_id       INT  NOT NULL,
    product_id          TEXT NOT NULL REFERENCES products(product_id),
    seller_id           TEXT REFERENCES sellers(seller_id),
    shipping_limit_date TIMESTAMP,
    price               NUMERIC(12,2) CHECK (price >= 0),
    freight_value       NUMERIC(12,2),
    discount_rate       NUMERIC(5,4),
    PRIMARY KEY (order_id, order_item_id)
);

CREATE TABLE order_payments (
    order_id             TEXT NOT NULL REFERENCES orders(order_id),
    payment_sequential   INT  NOT NULL,
    payment_type         TEXT,
    payment_installments INT,
    payment_value        NUMERIC(12,2),
    PRIMARY KEY (order_id, payment_sequential)
);

CREATE TABLE order_reviews (
    review_id               TEXT,
    order_id                TEXT REFERENCES orders(order_id),
    review_score            INT,
    review_comment_title    TEXT,
    review_comment_message  TEXT,
    review_creation_date    TIMESTAMP,
    review_answer_timestamp TIMESTAMP
);
