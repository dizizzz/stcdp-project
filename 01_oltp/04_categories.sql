INSERT INTO categories (category_id, category_name, parent_id) VALUES
 (1, 'Home',      NULL),
 (2, 'Tech',      NULL),
 (3, 'Lifestyle', NULL),
 (4, 'furniture',   1),
 (5, 'home_goods',  1),
 (6, 'electronics', 2),
 (7, 'auto',        2),
 (8, 'books',       3),
 (9, 'fashion',     3),
 (10,'toys',        3);

UPDATE products p
SET category_id = c.category_id
FROM categories c
WHERE c.category_name = p.product_category_name;

SELECT count(*) AS products_without_category FROM products WHERE category_id IS NULL;
