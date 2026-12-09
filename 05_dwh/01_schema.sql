BEGIN;

CREATE SCHEMA IF NOT EXISTS dwh;

CREATE TABLE IF NOT EXISTS dwh.dim_customer (
    customer_key             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    customer_unique_id       TEXT NOT NULL CHECK (btrim(customer_unique_id) <> ''),
    customer_name            TEXT,
    customer_gender          TEXT,
    customer_age             INT,
    customer_zip_code_prefix TEXT,
    customer_city            TEXT,
    customer_state           CHAR(2),
    customer_segment         TEXT,
    valid_from               TIMESTAMPTZ NOT NULL,
    valid_to                 TIMESTAMPTZ,
    UNIQUE (customer_unique_id, valid_from),
    CHECK (valid_to IS NULL OR valid_to > valid_from)
);

CREATE UNIQUE INDEX IF NOT EXISTS dim_customer_one_current
    ON dwh.dim_customer (customer_unique_id) WHERE valid_to IS NULL;

CREATE TABLE IF NOT EXISTS dwh.dim_product (
    product_key    BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_id     TEXT NOT NULL UNIQUE CHECK (btrim(product_id) <> ''),
    product_name   TEXT,
    product_brand  TEXT,
    category_name  TEXT,
    category_group TEXT
);

CREATE TABLE IF NOT EXISTS dwh.dim_date (
    full_date   DATE PRIMARY KEY,
    year        INT NOT NULL,
    quarter     INT NOT NULL,
    month       INT NOT NULL,
    month_start DATE NOT NULL
);

CREATE TABLE IF NOT EXISTS dwh.sales_fact (
    order_id      TEXT NOT NULL CHECK (btrim(order_id) <> ''),
    order_item_id INT NOT NULL CHECK (order_item_id > 0),
    customer_key  BIGINT NOT NULL REFERENCES dwh.dim_customer (customer_key),
    product_key   BIGINT NOT NULL REFERENCES dwh.dim_product (product_key),
    sale_date     DATE NOT NULL REFERENCES dwh.dim_date (full_date),
    revenue       NUMERIC(12,2) NOT NULL CHECK (revenue >= 0 AND revenue <> 'NaN'::numeric),
    PRIMARY KEY (order_id, order_item_id)
);

CREATE INDEX IF NOT EXISTS sales_fact_customer_idx ON dwh.sales_fact (customer_key);
CREATE INDEX IF NOT EXISTS sales_fact_product_idx ON dwh.sales_fact (product_key);
CREATE INDEX IF NOT EXISTS sales_fact_date_idx ON dwh.sales_fact (sale_date);

CREATE TABLE IF NOT EXISTS dwh.etl_log (
    run_id        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    step          TEXT NOT NULL,
    started_at    TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    finished_at   TIMESTAMPTZ,
    status        TEXT NOT NULL DEFAULT 'running' CHECK (status IN ('running', 'success', 'failed')),
    rows_read     BIGINT,
    rows_written  BIGINT,
    rows_deleted  BIGINT,
    rows_rejected BIGINT,
    error_message TEXT,
    CHECK ((status = 'running') = (finished_at IS NULL))
);

CREATE TABLE IF NOT EXISTS dwh.rejected_rows (
    order_id      TEXT NOT NULL,
    order_item_id INT NOT NULL,
    run_id        BIGINT NOT NULL REFERENCES dwh.etl_log (run_id),
    reason        TEXT NOT NULL,
    raw_row       JSONB NOT NULL,
    PRIMARY KEY (order_id, order_item_id)
);

COMMIT;
