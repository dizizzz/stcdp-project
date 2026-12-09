COPY sellers      FROM '/work/data/raw/sellers.csv'        WITH (FORMAT csv, HEADER true);
COPY geolocation  FROM '/work/data/raw/geolocation.csv'    WITH (FORMAT csv, HEADER true);
COPY customers    FROM '/work/data/raw/customers.csv'      WITH (FORMAT csv, HEADER true);

COPY products (product_id, product_category_name, product_name, product_brand,
               product_weight_g, product_length_cm, product_height_cm,
               product_width_cm, cost, price)
     FROM '/work/data/raw/products.csv'                    WITH (FORMAT csv, HEADER true);

COPY orders         FROM '/work/data/raw/orders.csv'         WITH (FORMAT csv, HEADER true);
COPY order_items    FROM '/work/data/raw/order_items.csv'    WITH (FORMAT csv, HEADER true);
COPY order_payments FROM '/work/data/raw/order_payments.csv' WITH (FORMAT csv, HEADER true);
COPY order_reviews  FROM '/work/data/raw/order_reviews.csv'  WITH (FORMAT csv, HEADER true);

SELECT 'customers' AS tbl, count(*) FROM customers
UNION ALL SELECT 'orders',         count(*) FROM orders
UNION ALL SELECT 'order_items',    count(*) FROM order_items
UNION ALL SELECT 'products',       count(*) FROM products
UNION ALL SELECT 'sellers',        count(*) FROM sellers
UNION ALL SELECT 'geolocation',    count(*) FROM geolocation
UNION ALL SELECT 'order_payments', count(*) FROM order_payments
UNION ALL SELECT 'order_reviews',  count(*) FROM order_reviews;
