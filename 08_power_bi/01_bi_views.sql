BEGIN;
SET LOCAL work_mem = '4MB';
SET LOCAL max_parallel_workers_per_gather = 0;

CREATE OR REPLACE VIEW dwh.bi_monthly_category AS
SELECT d.month_start, p.category_name AS category, sum(f.revenue) AS revenue
FROM dwh.sales_fact f
JOIN dwh.dim_date d ON d.full_date = f.sale_date
JOIN dwh.dim_product p USING (product_key)
GROUP BY d.month_start, p.category_name;

CREATE OR REPLACE VIEW dwh.bi_order_totals AS
SELECT coalesce(d.year, 0) AS report_year, count(DISTINCT f.order_id) AS orders
FROM dwh.sales_fact f
JOIN dwh.dim_date d ON d.full_date = f.sale_date
GROUP BY GROUPING SETS ((d.year), ());

CREATE OR REPLACE VIEW dwh.bi_top_customers AS
WITH totals AS (
    SELECT coalesce(d.year, 0) AS report_year, c.customer_unique_id AS customer_id,
           sum(f.revenue) AS revenue
    FROM dwh.sales_fact f
    JOIN dwh.dim_date d ON d.full_date = f.sale_date
    JOIN dwh.dim_customer c USING (customer_key)
    GROUP BY GROUPING SETS ((d.year, c.customer_unique_id), (c.customer_unique_id))
), ranked AS (
    SELECT *, row_number() OVER (PARTITION BY report_year ORDER BY revenue DESC, customer_id) AS position
    FROM totals
)
SELECT report_year, customer_id, revenue FROM ranked WHERE position <= 10;

CREATE OR REPLACE VIEW dwh.bi_top_products AS
WITH totals AS (
    SELECT coalesce(d.year, 0) AS report_year, p.product_name AS product, sum(f.revenue) AS revenue
    FROM dwh.sales_fact f
    JOIN dwh.dim_date d ON d.full_date = f.sale_date
    JOIN dwh.dim_product p USING (product_key)
    GROUP BY GROUPING SETS ((d.year, p.product_name), (p.product_name))
), ranked AS (
    SELECT *, row_number() OVER (PARTITION BY report_year ORDER BY revenue DESC, product) AS position
    FROM totals
)
SELECT report_year, product, revenue FROM ranked WHERE position <= 10;

CREATE MATERIALIZED VIEW IF NOT EXISTS dwh.bi_monthly_category_cache
    AS SELECT * FROM dwh.bi_monthly_category WITH NO DATA;
CREATE MATERIALIZED VIEW IF NOT EXISTS dwh.bi_order_totals_cache
    AS SELECT * FROM dwh.bi_order_totals WITH NO DATA;
CREATE MATERIALIZED VIEW IF NOT EXISTS dwh.bi_top_customers_cache
    AS SELECT * FROM dwh.bi_top_customers WITH NO DATA;
CREATE MATERIALIZED VIEW IF NOT EXISTS dwh.bi_top_products_cache
    AS SELECT * FROM dwh.bi_top_products WITH NO DATA;

REFRESH MATERIALIZED VIEW dwh.bi_monthly_category_cache;
REFRESH MATERIALIZED VIEW dwh.bi_order_totals_cache;
REFRESH MATERIALIZED VIEW dwh.bi_top_customers_cache;
REFRESH MATERIALIZED VIEW dwh.bi_top_products_cache;

GRANT SELECT ON dwh.bi_monthly_category_cache, dwh.bi_order_totals_cache,
    dwh.bi_top_customers_cache, dwh.bi_top_products_cache TO analyst;

COMMIT;
