-- Виручка рахується по order_items.price(лише доставлені замовлення)

-- 1. Топ-10 товарів за виручкою
SELECT p.product_id, p.product_name, c.category_name,
       count(DISTINCT i.order_id)   AS orders_cnt,
       round(sum(i.price), 2)       AS revenue
FROM order_items i
JOIN orders   o ON o.order_id = i.order_id AND o.order_status = 'delivered'
JOIN products p ON p.product_id = i.product_id
JOIN categories c ON c.category_id = p.category_id
GROUP BY p.product_id, p.product_name, c.category_name
ORDER BY revenue DESC
LIMIT 10;

-- 2. Середній чек по місяцях (віконна функція)
WITH monthly AS (
    SELECT date_trunc('month', o.order_purchase_timestamp)::date AS month,
           o.order_id,
           sum(i.price) AS order_total
    FROM orders o
    JOIN order_items i ON i.order_id = o.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1, 2
)
SELECT DISTINCT month,
       round(avg(order_total) OVER (PARTITION BY month), 2) AS avg_check
FROM monthly
ORDER BY month;

-- 3. Кумулятивний дохід
WITH monthly AS (
    SELECT date_trunc('month', o.order_purchase_timestamp)::date AS month,
           sum(i.price) AS revenue
    FROM orders o
    JOIN order_items i ON i.order_id = o.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1
)
SELECT month,
       round(revenue, 2) AS revenue,
       round(sum(revenue) OVER (ORDER BY month ROWS UNBOUNDED PRECEDING), 2) AS cumulative
FROM monthly
ORDER BY month;

-- 4. Зміна доходу місяць-до-місяця
WITH monthly AS (
    SELECT date_trunc('month', o.order_purchase_timestamp)::date AS month,
           sum(i.price) AS revenue
    FROM orders o
    JOIN order_items i ON i.order_id = o.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1
)
SELECT month,
       round(revenue, 2) AS revenue,
       round(lag(revenue) OVER (ORDER BY month), 2) AS prev_month,
       round(100 * (revenue - lag(revenue) OVER (ORDER BY month))
             / lag(revenue) OVER (ORDER BY month), 1) AS mom_pct
FROM monthly
ORDER BY month;
