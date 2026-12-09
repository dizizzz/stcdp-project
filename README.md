# Груповий проєкт

З курсу "Сховища, канали передачі та обробки даних"

Виконали:

* Боб'як Соломія

* Янів Петро

* Москва Мирослав

* Чечельницька Марина

## Датасет

E-Commerce U.S Dataset (2019–2025, 1M orders)

https://www.kaggle.com/datasets/limjeongeun/synthetic-u-s-e-commerce-dataset-1m-orders

CSV завантажити в `data/raw/`

## Файли

| Папка | Що всередині | 
| ----- | ----- | 
| `01_oltp` | Схема, завантаження CSV, профайлінг, дерево категорій, індекси | 
| `02_analytics` | Віконні функції, рекурсивний CTE, `GROUP BY CUBE` | 
| `03_data_lake` | SQL-підготовка даних для експорту та ноутбук Google Colab `03_csv_parquet.ipynb` (CSV → Parquet, партиціювання та стиснення) | 
| `04_etl` | Еталонні SQL-запити та ноутбуки Google Colab: `04_batch.ipynb` (місячний дохід) і `04_struct_stream.ipynb` (Structured Streaming із `tumbling window` + `watermark`) | 
| `data/raw` | CSV з Kaggle (не комітяться) | 
| `data/lake_export` | Експортовані CSV з PostgreSQL (не комітяться) | 
| `data/lake` | Партиційовані Parquet-файли Data Lake (не комітяться) | 

## Запуск

### 1. Підготовка даних (OLTP)

```
docker compose up -d

docker exec -it stcdp-project-db psql -U project -d project -f //work/01_oltp/01_schema.sql
docker exec -it stcdp-project-db psql -U project -d project -f //work/01_oltp/02_load.sql
docker exec -it stcdp-project-db psql -U project -d project -f //work/01_oltp/04_categories.sql
docker exec -it stcdp-project-db psql -U project -d project -f //work/01_oltp/05_indexes.sql

```

### 2. Перевірки й аналітика

```
docker exec -it stcdp-project-db psql -U project -d project -P pager=off -f //work/01_oltp/03_profiling.sql
docker exec -it stcdp-project-db psql -U project -d project -P pager=off -f //work/02_analytics/01_windows.sql
docker exec -it stcdp-project-db psql -U project -d project -P pager=off -f //work/02_analytics/02_hierarchy.sql
docker exec -it stcdp-project-db psql -U project -d project -P pager=off -f //work/02_analytics/03_cube.sql

```

### 3. Data Lake (експорт у CSV та конвертація у Parquet через Google Colab)

1. Експортуйте таблиці з PostgreSQL у CSV у чистому UTF-8 (через `cmd /c` у PowerShell, щоб уникнути UTF-16 BOM):

```
New-Item -ItemType Directory -Path ".\data\lake_export" -Force
New-Item -ItemType Directory -Path ".\data\lake" -Force

cmd /c "docker exec -i stcdp-project-db psql -U project -d project -c \"\copy (SELECT * FROM orders) TO STDOUT WITH CSV HEADER\" > data\lake_export\orders.csv"
cmd /c "docker exec -i stcdp-project-db psql -U project -d project -c \"\copy (SELECT * FROM order_items) TO STDOUT WITH CSV HEADER\" > data\lake_export\order_items.csv"
cmd /c "docker exec -i stcdp-project-db psql -U project -d project -c \"\copy (SELECT * FROM products) TO STDOUT WITH CSV HEADER\" > data\lake_export\products.csv"
cmd /c "docker exec -i stcdp-project-db psql -U project -d project -c \"\copy (SELECT * FROM categories) TO STDOUT WITH CSV HEADER\" > data\lake_export\categories.csv"

```

2. Відкрийте ноутбук **`03_data_lake/03_csv_parquet.ipynb`** у **Google Colab**.
3. Завантажте CSV-файли з `data/lake_export/` у `/content/` (панель **Files** зліва у Colab) та запустіть усі комірки ноутбука для конвертації CSV у партиційований за місяцем замовлення Parquet (кодек `snappy` або `zstd`) у `/content/data_lake`.

### 4. Обробка даних (ETL / Spark у Google Colab)

1. **Пакетна обробка (Batch):**
   * Відкрийте **`04_etl/04_batch.ipynb`** у **Google Colab** (у тій самій сесії, де створено `/content/data_lake`, або попередньо завантаживши архів Data Lake) та виконайте комірки для розрахунку доходу по місяцях.
   * За потреби звірте результат з еталонним SQL-запитом у PostgreSQL:
     ```
     docker exec -it stcdp-project-db psql -U project -d project -P pager=off -f //work/04_etl/01_batch_monthly_revenue.sql
     ```
2. **Потокова обробка (Spark Structured Streaming):**
   * Відкрийте **`04_etl/04_struct_stream.ipynb`** у **Google Colab** та запустіть комірки для імітації потоку замовлень у реальному часі з агрегацією у часовому вікні (`tumbling window`) та `watermark`.
