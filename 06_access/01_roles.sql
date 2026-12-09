BEGIN;

DO $$
DECLARE
    role_name TEXT;
BEGIN
    FOREACH role_name IN ARRAY ARRAY['admin', 'analyst', 'etl_user'] LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = role_name) THEN
            EXECUTE format('CREATE ROLE %I NOLOGIN', role_name);
        END IF;
    END LOOP;
END;
$$;

ALTER SCHEMA dwh OWNER TO admin;
ALTER TABLE dwh.dim_customer OWNER TO admin;
ALTER TABLE dwh.dim_product OWNER TO admin;
ALTER TABLE dwh.dim_date OWNER TO admin;
ALTER TABLE dwh.sales_fact OWNER TO admin;
ALTER TABLE dwh.etl_log OWNER TO admin;
ALTER TABLE dwh.rejected_rows OWNER TO admin;
ALTER FUNCTION dwh.load_sales() OWNER TO admin;

REVOKE ALL ON SCHEMA dwh FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA dwh FROM PUBLIC;
REVOKE ALL ON FUNCTION dwh.load_sales() FROM PUBLIC;

-- Власник функції читає лише потрібні джерела; etl_user запускає її через EXECUTE.
GRANT USAGE ON SCHEMA public TO admin;
GRANT SELECT ON public.customers, public.orders, public.order_items, public.products,
    public.categories TO admin;

GRANT USAGE ON SCHEMA dwh TO analyst, etl_user;
GRANT SELECT ON dwh.sales_fact, dwh.dim_customer, dwh.dim_product, dwh.dim_date TO analyst;
GRANT SELECT ON dwh.etl_log, dwh.rejected_rows TO etl_user;
GRANT EXECUTE ON FUNCTION dwh.load_sales() TO etl_user;

COMMIT;
