-- NULL у ключових колонках
SELECT 'customers.customer_unique_id' AS col, count(*) FILTER (WHERE customer_unique_id IS NULL) AS nulls FROM customers
UNION ALL SELECT 'customers.customer_state',  count(*) FILTER (WHERE customer_state IS NULL)  FROM customers
UNION ALL SELECT 'orders.order_purchase_timestamp', count(*) FILTER (WHERE order_purchase_timestamp IS NULL) FROM orders
UNION ALL SELECT 'orders.order_delivered_customer_date', count(*) FILTER (WHERE order_delivered_customer_date IS NULL) FROM orders
UNION ALL SELECT 'products.product_category_name', count(*) FILTER (WHERE product_category_name IS NULL) FROM products
UNION ALL SELECT 'products.price', count(*) FILTER (WHERE price IS NULL) FROM products
UNION ALL SELECT 'order_items.price', count(*) FILTER (WHERE price IS NULL) FROM order_items;

-- дублікати
SELECT 'customer_unique_id дублікатів' AS check, count(*) FROM (
    SELECT customer_unique_id FROM customers GROUP BY 1 HAVING count(*) > 1) t
UNION ALL
SELECT 'review_id дублікатів', count(*) FROM (
    SELECT review_id FROM order_reviews GROUP BY 1 HAVING count(*) > 1) t;

-- діапазони
SELECT min(order_purchase_timestamp) AS date_from,
       max(order_purchase_timestamp) AS date_to,
       count(DISTINCT order_status)  AS statuses
FROM orders;

SELECT min(price) AS price_min, max(price) AS price_max,
       round(avg(price), 2) AS price_avg
FROM order_items;

-- категорії товарів
SELECT product_category_name, count(*) AS products
FROM products GROUP BY 1 ORDER BY 2 DESC;
