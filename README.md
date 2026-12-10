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
| `05_dwh` | SQL-скрипти для зіркової схеми, SCD 2 і завантаження даних, [ERD](05_dwh/erd.drawio) |
| `06_access` | SQL-скрипт для створення ролей `admin`, `analyst`, `etl_user` |
| [`07_orchestration`](07_orchestration) | Python-оркестратор кроків 3–6, оновлення вітрини звітності та залежності |
| [`08_power_bi`](08_power_bi) | Проєкт Power BI, SQL-подання для імпорту та перегляд звіту |
| `data/raw` | CSV з Kaggle (не комітяться) | 
| `data/lake_export` | Експортовані CSV з PostgreSQL (не комітяться) | 
| `data/lake` | Партиційовані Parquet-файли Data Lake (не комітяться) | 

## Запуск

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

### 5. Моделювання сховища (DWH)

1. Після завантаження OLTP і побудови категорій створіть зіркову схему та функцію завантаження:
   ```
   docker exec -it stcdp-project-db psql -U project -d project -v ON_ERROR_STOP=1 -f //work/05_dwh/01_schema.sql -f //work/05_dwh/02_etl.sql
   ```
2. Завантажте дані у сховище:
   ```
   docker exec -it stcdp-project-db psql -U project -d project -v ON_ERROR_STOP=1 -f //work/05_dwh/03_load.sql
   ```
3. Для повторного завантаження виконайте ту саму команду. Результати запусків є в `dwh.etl_log`, відхилені рядки — у `dwh.rejected_rows`. У разі помилки `03_load.sql` повертає ненульовий код завершення.

### 6. Ролі та доступ

1. Налаштуйте ролі `admin`, `analyst` і `etl_user`. Після перебудови OLTP виконайте цей скрипт ще раз, щоб відновити права на джерела:
   ```
   docker exec -it stcdp-project-db psql -U project -d project -v ON_ERROR_STOP=1 -f //work/06_access/01_roles.sql
   ```
2. **Перевірка прав через `SET ROLE`:**
   * Прочитайте факт від імені **`analyst`**:
     ```
     docker exec -it stcdp-project-db psql -U project -d project -c "SET ROLE analyst; SELECT count(*) AS sales_lines, sum(revenue) AS revenue FROM dwh.sales_fact;"
     ```
   * Запустіть завантаження від імені **`etl_user`**:
     ```
     docker exec -it stcdp-project-db psql -U project -d project -v ON_ERROR_STOP=1 -c "SET ROLE etl_user" -f //work/05_dwh/03_load.sql
     ```

Для підключення Power BI до PostgreSQL (`localhost:5433`, база `project`) надайте роль `analyst` окремому користувачеві з `LOGIN`.

### 7. Оркестрація процесу

[`07_orchestration/pipeline.py`](07_orchestration/pipeline.py) об’єднує кроки 3–6 в один послідовний запуск. Підготуйте PostgreSQL і завантажте OLTP-дані з категоріями за кроком 1. Для запуску потрібні Python 3.11 і JDK 17.

У PowerShell з кореня репозиторію створіть віртуальне середовище, встановіть залежності й налаштуйте підключення до PostgreSQL у `.env`.

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r .\07_orchestration\requirements.txt
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
```

Перевірте відповідність параметрів `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER` і `DB_PASSWORD` локальній базі та запустіть конвеєр.

```powershell
.\.venv\Scripts\python.exe .\07_orchestration\pipeline.py
```

| Етап у `dwh.etl_log` | Результат |
| --- | --- |
| `export_csv` | Експорт таблиць `orders`, `order_items`, `order_payments`, `products` і `categories` у `data/lake_export/`. |
| `create_data_lake` | Збереження Parquet із кодеком Snappy в `data/lake/` і партиціювання замовлень за місяцем купівлі. |
| `spark_batch` | Розрахунок місячного доходу за доставленими замовленнями та збереження результату в Parquet. |
| `spark_streaming` | Імітація нових замовлень із 10-секундними вікнами та watermark 15 секунд. Агрегати виводяться в консоль. |
| `load_dwh` | Завантаження сховища через `dwh.load_sales()`. |
| `configure_roles` | Налаштування ролей і прав доступу скриптом `06_access/01_roles.sql`. |
| `refresh_reporting` | Створення й оновлення матеріалізованого подання `dwh.monthly_revenue`, яке містить дохід і кількість унікальних замовлень за місяць. |

Під час виконання етап має статус `running`. Після завершення оркестратор записує `success` або `failed`, час завершення та, за наявності, повідомлення про помилку. Після помилки наступні етапи не запускаються. Наприкінці успішного запуску в консолі з’являється `PIPELINE COMPLETED SUCCESSFULLY`.

Перевірте сім останніх записів оркестратора та результат оновлення вітрини.

```sql
SELECT step, status, finished_at, error_message
FROM dwh.etl_log
WHERE step IN ('export_csv', 'create_data_lake', 'spark_batch',
               'spark_streaming', 'load_dwh', 'configure_roles',
               'refresh_reporting')
ORDER BY run_id DESC
LIMIT 7;

SELECT month_start, total_revenue, orders_count
FROM dwh.monthly_revenue
ORDER BY month_start DESC
LIMIT 5;
```

**Внесок Чечельницької Марини.** Реалізація Python-оркестратора, журналювання етапів і підготовка місячної вітрини звітності.

Крок 7 завершується оновленням місячної вітрини `dwh.monthly_revenue`. Для аналітики за роками, товарами, клієнтами та категоріями крок 8 готує додаткові агрегати з того самого сховища.

#### Приклад запуску SQL-етапів

На скриншотах зафіксовано окремий запуск `07_orchestrator/run_pipeline.py`. Скрипт створив схему DWH, підготував ETL, завантажив дані та застосував ролі. Результати цього запуску записано в таблицю `etl_log` зі стовпцем `step_name`.

![Запуск SQL-сценарію в терміналі. Усі чотири етапи мають статус SUCCESS.](07_orchestration/images/sql-pipeline-run.png)

Запуск SQL-сценарію в терміналі. Усі чотири етапи мають статус SUCCESS.

![Журнал SQL-сценарію. Час початку, час завершення та статус кожного етапу.](07_orchestration/images/sql-pipeline-log.png)

Журнал SQL-сценарію. Час початку, час завершення та статус кожного етапу.

### 8. Візуалізація в Power BI

1. Після завантаження DWH виконайте [`08_power_bi/01_bi_views.sql`](08_power_bi/01_bi_views.sql) у базі `project`. Скрипт підготує місячні підсумки за категоріями, кількість унікальних замовлень і рейтинги клієнтів та товарів за рік і весь період.
2. Відкрийте [`STCDP Sales.pbip`](08_power_bi/STCDP%20Sales.pbip) у Power BI Desktop. Джерело — PostgreSQL `localhost:5432`, база `project`. Під час першого підключення використайте роль із правом читання схеми `dwh` і натисніть **Оновити**.
3. На сторінці **Огляд продажів** є дохід по місяцях, продажі за категоріями, топ-10 клієнтів і топ-10 товарів. Фільтр року застосовується до всієї сторінки. Картка **Останній місяць · YoY** порівнює виручку з тим самим місяцем попереднього року.
4. Змініть **What-if · знижка** від 0% до 30%. Сценарна картка показує виручку за незмінного обсягу продажів. При знижці 10% виручка за весь період становила б 819,55 млн USD.

Контрольний перегляд сторінки «Огляд продажів» за результатами SQL-запитів до PostgreSQL.

![Огляд продажів](08_power_bi/sales-overview.png)

[Опис підключення та контрольні результати](08_power_bi/README.md).
