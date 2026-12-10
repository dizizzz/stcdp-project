CREATE MATERIALIZED VIEW IF NOT EXISTS
    dwh.monthly_revenue AS
SELECT
    d.month_start,
    SUM(f.revenue) AS total_revenue,
    COUNT(DISTINCT f.order_id) AS orders_count
FROM dwh.sales_fact f
JOIN dwh.dim_date d
    ON f.sale_date = d.full_date
GROUP BY d.month_start;

REFRESH MATERIALIZED VIEW dwh.monthly_revenue;

GRANT SELECT ON dwh.monthly_revenue TO analyst;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_roles
        WHERE rolname = 'powerbi_user'
    ) THEN
        CREATE ROLE powerbi_user
        LOGIN PASSWORD 'powerbi_pass';
    END IF;
END
$$;

GRANT CONNECT ON DATABASE project TO powerbi_user;
GRANT analyst TO powerbi_user;