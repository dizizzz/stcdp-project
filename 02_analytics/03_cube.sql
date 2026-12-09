SELECT
    CASE WHEN GROUPING(c.category_name) = 1 THEN 'УСІ КАТЕГОРІЇ' ELSE c.category_name END AS category,
    CASE WHEN GROUPING(y.yr) = 1 THEN 'УСІ РОКИ' ELSE y.yr::text END AS year,
    count(DISTINCT i.order_id) AS orders_cnt,
    round(sum(i.price), 2)     AS revenue
FROM order_items i
JOIN orders o ON o.order_id = i.order_id AND o.order_status = 'delivered'
JOIN LATERAL (SELECT extract(year FROM o.order_purchase_timestamp)::int AS yr) y ON true
JOIN products p   ON p.product_id = i.product_id
JOIN categories c ON c.category_id = p.category_id
GROUP BY CUBE (c.category_name, y.yr)
ORDER BY category, year;
