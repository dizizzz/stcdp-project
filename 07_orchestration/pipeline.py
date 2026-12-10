
import os
import time
from pathlib import Path

import psycopg2
from dotenv import load_dotenv
from pyspark.sql import SparkSession
from pyspark.sql import functions as F


ROOT = Path(__file__).resolve().parents[1]

load_dotenv(ROOT / ".env")

DB_CONFIG = {
    "host": os.getenv("DB_HOST", "localhost"),
    "port": int(os.getenv("DB_PORT", "5433")),
    "dbname": os.getenv("DB_NAME", "project"),
    "user": os.getenv("DB_USER", "project"),
    "password": os.getenv("DB_PASSWORD", "project_pass")
}

EXPORT_DIR = ROOT / "data" / "lake_export"
LAKE_DIR = ROOT / "data" / "lake"

EXPORT_DIR.mkdir(parents=True, exist_ok=True)
LAKE_DIR.mkdir(parents=True, exist_ok=True)

TABLES = [
    "orders",
    "order_items",
    "order_payments",
    "products",
    "categories"
]


def connect():
    return psycopg2.connect(**DB_CONFIG)


def execute_sql_file(path):
    sql = (ROOT / path).read_text(encoding="utf-8")

    with connect() as conn:
        with conn.cursor() as cur:
            cur.execute(sql)


def run_step(name, action):
    print(f"\n=== START: {name} ===")

    with connect() as conn:
        with conn.cursor() as cur:
            cur.execute("""
                INSERT INTO dwh.etl_log (step, status)
                VALUES (%s, 'running')
                RETURNING run_id
            """, (name,))

            run_id = cur.fetchone()[0]

    try:
        action()

        with connect() as conn:
            with conn.cursor() as cur:
                cur.execute("""
                    UPDATE dwh.etl_log
                    SET status = 'success',
                        finished_at = clock_timestamp()
                    WHERE run_id = %s
                """, (run_id,))

        print(f"SUCCESS: {name}")

    except Exception as error:
        with connect() as conn:
            with conn.cursor() as cur:
                cur.execute("""
                    UPDATE dwh.etl_log
                    SET status = 'failed',
                        finished_at = clock_timestamp(),
                        error_message = %s
                    WHERE run_id = %s
                """, (str(error), run_id))

        print(f"FAILED: {name}")
        raise


# STEP 3: Export data from PostgreSQL

def export_csv():
    with connect() as conn:
        with conn.cursor() as cur:

            for table in TABLES:
                path = EXPORT_DIR / f"{table}.csv"

                with path.open(
                    "w",
                    encoding="utf-8",
                    newline=""
                ) as file:
                    cur.copy_expert(
                        f"COPY (SELECT * FROM public.{table}) "
                        "TO STDOUT WITH CSV HEADER",
                        file
                    )

                print(f"Exported: {table}")


# STEP 3: CSV -> Parquet

def create_data_lake():
    for table in TABLES:
        df = spark.read.option("header", True).csv(
            str(EXPORT_DIR / f"{table}.csv")
        )

        df.write.mode("overwrite").parquet(
            str(LAKE_DIR / f"{table}_parquet")
        )

        print(f"Parquet created: {table}")

    orders = spark.read.parquet(
        str(LAKE_DIR / "orders_parquet")
    )

    orders = orders.withColumn(
        "order_year_month",
        F.date_format(
            F.to_timestamp("order_purchase_timestamp"),
            "yyyy-MM"
        )
    )

    orders.write.mode("overwrite") \
        .partitionBy("order_year_month") \
        .parquet(
            str(LAKE_DIR / "orders_partitioned_parquet")
        )


# STEP 4: Batch processing

def batch_processing():
    orders = spark.read.parquet(
        str(LAKE_DIR / "orders_parquet")
    )

    items = spark.read.parquet(
        str(LAKE_DIR / "order_items_parquet")
    )

    monthly_revenue = (
        orders
        .filter(F.col("order_status") == "delivered")
        .join(items, "order_id")
        .withColumn(
            "month",
            F.date_format(
                F.to_timestamp("order_purchase_timestamp"),
                "yyyy-MM"
            )
        )
        .withColumn(
            "line_revenue",
            F.col("price").cast("decimal(18,2)")
        )
        .filter(
            F.col("month").isNotNull()
            & F.col("line_revenue").isNotNull()
            & (F.col("line_revenue") >= 0)
        )
        .groupBy("month")
        .agg(
            F.round(
                F.sum("line_revenue"), 2
            ).alias("monthly_revenue"),
            F.countDistinct(
                "order_id"
            ).alias("orders_count")
        )
        .orderBy("month")
    )

    monthly_revenue.show(100, truncate=False)

    monthly_revenue.write.mode("overwrite").parquet(
        str(LAKE_DIR / "monthly_revenue")
    )


# STEP 4: Structured Streaming

def streaming_processing():
    stream = (
        spark.readStream
        .format("rate")
        .option("rowsPerSecond", 5)
        .load()
        .select(
            F.col("timestamp").alias("event_time"),
            F.col("value").alias("order_id"),
            F.round(
                15 + F.rand() * 250, 2
            ).alias("amount")
        )
    )

    result = (
        stream
        .withWatermark("event_time", "15 seconds")
        .groupBy(
            F.window("event_time", "10 seconds")
        )
        .agg(
            F.round(
                F.sum("amount"), 2
            ).alias("revenue"),
            F.count("order_id").alias("orders_count")
        )
    )

    query = (
        result.writeStream
        .format("memory")
        .outputMode("update")
        .queryName("realtime_revenue")
        .trigger(processingTime="5 seconds")
        .start()
    )

    try:
        for i in range(4):
            time.sleep(10)

            if query.exception() is not None:
                raise query.exception()

            spark.sql("""
                SELECT *
                FROM realtime_revenue
                ORDER BY window
            """).show(truncate=False)

        if not query.lastProgress:
            raise RuntimeError(
                "No streaming batches completed"
            )

    finally:
        query.stop()


# STEP 5: Load Data Warehouse

def load_dwh():
    execute_sql_file("05_dwh/02_etl.sql")

    with connect() as conn:
        with conn.cursor() as cur:
            cur.execute("""
                SELECT run_id, status
                FROM dwh.load_sales()
            """)

            run_id, status = cur.fetchone()

    if status != "success":
        raise RuntimeError(
            f"DWH load failed. Run ID: {run_id}"
        )

    print(f"DWH loaded. Run ID: {run_id}")


# STEP 6: Security roles

def configure_roles():
    execute_sql_file("06_access/01_roles.sql")


# STEP 7: Refresh reporting

def refresh_reporting():
    execute_sql_file(
        "07_orchestration/01_reporting.sql"
    )


if __name__ == "__main__":

    execute_sql_file("05_dwh/01_schema.sql")

    spark = (
        SparkSession.builder
        .appName("STCDP Pipeline")
        .master("local[2]")
        .config("spark.driver.memory", "2g")
        .config("spark.sql.shuffle.partitions", "8")
        .config(
            "spark.sql.parquet.compression.codec",
            "snappy"
        )
        .config(
            "spark.local.dir",
            str(LAKE_DIR / "spark_temp")
        )
        .getOrCreate()
    )

    spark.sparkContext.setLogLevel("ERROR")

    try:
        run_step("export_csv", export_csv)
        run_step("create_data_lake", create_data_lake)
        run_step("spark_batch", batch_processing)
        run_step("spark_streaming", streaming_processing)
        run_step("load_dwh", load_dwh)
        run_step("configure_roles", configure_roles)
        run_step("refresh_reporting", refresh_reporting)

        print("\nPIPELINE COMPLETED SUCCESSFULLY")

    finally:
        spark.stop()
