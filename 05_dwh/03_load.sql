\set ON_ERROR_STOP on

SELECT run_id, status = 'success' AS load_ok FROM dwh.load_sales() \gset

SELECT run_id, step, status, rows_read, rows_written, rows_deleted, rows_rejected,
       round(extract(epoch FROM finished_at - started_at), 2) AS seconds, error_message
FROM dwh.etl_log
WHERE run_id = :run_id;

\if :load_ok
\else
DO $$ BEGIN RAISE EXCEPTION 'DWH load failed. See dwh.etl_log.'; END; $$;
\endif
