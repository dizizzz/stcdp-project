BEGIN;

CREATE OR REPLACE FUNCTION dwh.load_sales()
RETURNS dwh.etl_log
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    result dwh.etl_log%ROWTYPE;
    version_at TIMESTAMPTZ;
    lines_read BIGINT;
    lines_written BIGINT;
    lines_deleted BIGINT;
    lines_rejected BIGINT;
BEGIN
    -- Одночасно дозволяємо лише один запуск завантаження.
    PERFORM pg_advisory_xact_lock(506, 1);
    INSERT INTO dwh.etl_log (step) VALUES ('load_sales') RETURNING * INTO result;

    BEGIN
        -- Повторні customer_id належать одному покупцеві. Беремо останній відомий стан.
        CREATE TEMP TABLE dwh_customer_snapshot ON COMMIT DROP AS
        SELECT DISTINCT ON (c.customer_unique_id)
               c.customer_unique_id, c.customer_name, c.customer_gender, c.customer_age,
               c.customer_zip_code_prefix, c.customer_city, c.customer_state, c.customer_segment
        FROM public.customers AS c
        LEFT JOIN public.orders AS o ON o.customer_id = c.customer_id
        WHERE btrim(c.customer_unique_id) <> ''
        ORDER BY c.customer_unique_id,
                 (CASE WHEN isfinite(o.order_purchase_timestamp) THEN o.order_purchase_timestamp END)
                     DESC NULLS LAST,
                 o.order_id DESC NULLS LAST, c.customer_id DESC;

        ANALYZE pg_temp.dwh_customer_snapshot;

        SELECT greatest(clock_timestamp(), max(valid_from) + interval '1 microsecond')
        INTO version_at
        FROM dwh.dim_customer;

        UPDATE dwh.dim_customer AS c
        SET valid_to = version_at
        FROM pg_temp.dwh_customer_snapshot AS s
        WHERE c.customer_unique_id = s.customer_unique_id
          AND c.valid_to IS NULL
          AND (c.customer_name, c.customer_gender, c.customer_age, c.customer_zip_code_prefix,
               c.customer_city, c.customer_state, c.customer_segment)
              IS DISTINCT FROM
              (s.customer_name, s.customer_gender, s.customer_age, s.customer_zip_code_prefix,
               s.customer_city, s.customer_state, s.customer_segment);

        INSERT INTO dwh.dim_customer (
            customer_unique_id, customer_name, customer_gender, customer_age,
            customer_zip_code_prefix, customer_city, customer_state, customer_segment, valid_from
        )
        SELECT s.customer_unique_id, s.customer_name, s.customer_gender, s.customer_age,
               s.customer_zip_code_prefix, s.customer_city, s.customer_state, s.customer_segment,
               version_at
        FROM pg_temp.dwh_customer_snapshot AS s
        WHERE NOT EXISTS (
            SELECT 1 FROM dwh.dim_customer AS c
            WHERE c.customer_unique_id = s.customer_unique_id AND c.valid_to IS NULL
        )
        ON CONFLICT (customer_unique_id) WHERE valid_to IS NULL DO NOTHING;

        INSERT INTO dwh.dim_product AS p (
            product_id, product_name, product_brand, category_name, category_group
        )
        SELECT s.product_id, s.product_name, s.product_brand,
               coalesce(c.category_name, s.product_category_name), parent.category_name
        FROM public.products AS s
        LEFT JOIN public.categories AS c ON c.category_id = s.category_id
        LEFT JOIN public.categories AS parent ON parent.category_id = c.parent_id
        WHERE btrim(s.product_id) <> ''
        ON CONFLICT (product_id) DO UPDATE
        SET product_name = excluded.product_name, product_brand = excluded.product_brand,
            category_name = excluded.category_name, category_group = excluded.category_group
        WHERE (p.product_name, p.product_brand, p.category_name, p.category_group)
              IS DISTINCT FROM
              (excluded.product_name, excluded.product_brand, excluded.category_name, excluded.category_group);

        -- Виручка рахується так само, як у кроці 2: price з позицій доставлених замовлень.
        CREATE TEMP TABLE dwh_sales_stage ON COMMIT DROP AS
        SELECT i.order_id, i.order_item_id, i.product_id, c.customer_unique_id,
               o.order_purchase_timestamp AS purchased_at, i.price AS revenue,
               CASE
                   WHEN btrim(i.order_id) = '' THEN 'empty_order_id'
                   WHEN i.order_item_id <= 0 THEN 'invalid_order_item_id'
                   WHEN o.order_purchase_timestamp IS NULL OR NOT isfinite(o.order_purchase_timestamp)
                       THEN 'invalid_purchase_timestamp'
                   WHEN nullif(btrim(c.customer_unique_id), '') IS NULL THEN 'missing_customer_unique_id'
                   WHEN btrim(i.product_id) = '' THEN 'empty_product_id'
                   WHEN i.price IS NULL OR i.price < 0 OR i.price = 'NaN'::numeric THEN 'invalid_price'
               END AS reason
        FROM public.order_items AS i
        JOIN public.orders AS o ON o.order_id = i.order_id
        JOIN public.customers AS c ON c.customer_id = o.customer_id
        WHERE o.order_status = 'delivered';

        ANALYZE pg_temp.dwh_sales_stage;

        SELECT count(*), count(reason) INTO lines_read, lines_rejected
        FROM pg_temp.dwh_sales_stage;

        INSERT INTO dwh.rejected_rows AS r (order_id, order_item_id, run_id, reason, raw_row)
        SELECT order_id, order_item_id, result.run_id, reason,
               jsonb_build_object(
                   'order_id', order_id, 'order_item_id', order_item_id,
                   'product_id', product_id, 'customer_unique_id', customer_unique_id,
                   'order_purchase_timestamp', purchased_at, 'price', revenue
               )
        FROM pg_temp.dwh_sales_stage
        WHERE reason IS NOT NULL
        ON CONFLICT (order_id, order_item_id) DO UPDATE
        SET run_id = excluded.run_id, reason = excluded.reason, raw_row = excluded.raw_row
        WHERE (r.reason, r.raw_row) IS DISTINCT FROM (excluded.reason, excluded.raw_row);

        DELETE FROM dwh.rejected_rows AS r
        WHERE NOT EXISTS (
            SELECT 1 FROM pg_temp.dwh_sales_stage AS s
            WHERE s.order_id = r.order_id AND s.order_item_id = r.order_item_id AND s.reason IS NOT NULL
        );

        -- Календар без пропусків, від початку першого до кінця останнього року продажів.
        WITH bounds AS (
            SELECT date_trunc('year', min(purchased_at))::date AS first_day,
                   (date_trunc('year', max(purchased_at)) + interval '1 year - 1 day')::date AS last_day
            FROM pg_temp.dwh_sales_stage WHERE reason IS NULL
        )
        INSERT INTO dwh.dim_date (full_date, year, quarter, month, month_start)
        SELECT day, extract(year FROM day), extract(quarter FROM day),
               extract(month FROM day), date_trunc('month', day::timestamp)::date
        FROM bounds
        CROSS JOIN LATERAL generate_series(0, last_day - first_day) AS days(offset_days)
        CROSS JOIN LATERAL (SELECT first_day + offset_days AS day) AS calendar
        ON CONFLICT (full_date) DO NOTHING;

        -- Якщо позиція вже завантажена для того ж покупця, лишаємо її історичний ключ.
        INSERT INTO dwh.sales_fact (order_id, order_item_id, customer_key, product_key, sale_date, revenue)
        SELECT s.order_id, s.order_item_id, coalesce(previous.customer_key, c.customer_key),
               p.product_key, s.purchased_at::date, s.revenue
        FROM pg_temp.dwh_sales_stage AS s
        LEFT JOIN dwh.dim_product AS p ON p.product_id = s.product_id
        LEFT JOIN dwh.dim_customer AS c
               ON c.customer_unique_id = s.customer_unique_id AND c.valid_to IS NULL
        LEFT JOIN dwh.sales_fact AS f USING (order_id, order_item_id)
        LEFT JOIN dwh.dim_customer AS previous
               ON previous.customer_key = f.customer_key
              AND previous.customer_unique_id = s.customer_unique_id
        WHERE s.reason IS NULL
          AND (f.customer_key, f.product_key, f.sale_date, f.revenue) IS DISTINCT FROM
              (coalesce(previous.customer_key, c.customer_key), p.product_key, s.purchased_at::date, s.revenue)
        ON CONFLICT (order_id, order_item_id) DO UPDATE
        SET customer_key = excluded.customer_key, product_key = excluded.product_key,
            sale_date = excluded.sale_date, revenue = excluded.revenue;
        GET DIAGNOSTICS lines_written = ROW_COUNT;

        DELETE FROM dwh.sales_fact AS f
        WHERE NOT EXISTS (
            SELECT 1 FROM pg_temp.dwh_sales_stage AS s
            WHERE s.order_id = f.order_id AND s.order_item_id = f.order_item_id AND s.reason IS NULL
        );
        GET DIAGNOSTICS lines_deleted = ROW_COUNT;

        DROP TABLE pg_temp.dwh_customer_snapshot, pg_temp.dwh_sales_stage;

        UPDATE dwh.etl_log
        SET finished_at = clock_timestamp(), status = 'success',
            rows_read = lines_read, rows_written = lines_written,
            rows_deleted = lines_deleted, rows_rejected = lines_rejected
        WHERE run_id = result.run_id
        RETURNING * INTO result;
    EXCEPTION WHEN OTHERS THEN
        -- Внутрішній блок відкочує зміни DWH, а запис запуску лишається.
        UPDATE dwh.etl_log
        SET finished_at = clock_timestamp(), status = 'failed', error_message = SQLSTATE || ': ' || SQLERRM
        WHERE run_id = result.run_id
        RETURNING * INTO result;
    END;

    RETURN result;
END;
$$;

REVOKE ALL ON FUNCTION dwh.load_sales() FROM PUBLIC;

COMMIT;
