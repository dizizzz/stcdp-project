WITH RECURSIVE tree AS (
    SELECT category_id, category_name, parent_id,
           category_name::text AS category_path,
           1 AS level
    FROM categories
    WHERE parent_id IS NULL

    UNION ALL

    SELECT c.category_id, c.category_name, c.parent_id,
           t.category_path || ' > ' || c.category_name,
           t.level + 1
    FROM categories c
    JOIN tree t ON t.category_id = c.parent_id
)
SELECT category_id, category_path, level
FROM tree
ORDER BY category_path;

-- виручка по вузлах дерева
WITH RECURSIVE tree AS (
    SELECT category_id, category_name, parent_id,
           category_name::text AS category_path, 1 AS level
    FROM categories WHERE parent_id IS NULL
    UNION ALL
    SELECT c.category_id, c.category_name, c.parent_id,
           t.category_path || ' > ' || c.category_name, t.level + 1
    FROM categories c JOIN tree t ON t.category_id = c.parent_id
)
SELECT t.category_path, t.level,
       count(DISTINCT i.order_id) AS orders_cnt,
       round(sum(i.price), 2)     AS revenue
FROM tree t
JOIN products p   ON p.category_id = t.category_id
JOIN order_items i ON i.product_id = p.product_id
JOIN orders o      ON o.order_id = i.order_id AND o.order_status = 'delivered'
GROUP BY t.category_path, t.level
ORDER BY revenue DESC;
