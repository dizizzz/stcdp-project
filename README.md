# Груповий проєкт

З курсу "Сховища, канали передачі та обробки даних"

Виконали:

- Боб'як Соломія
- Янів Петро
- Москва Мирослав
- Чечельницька Марина

## Датасет
E-Commerce U.S Dataset (2019–2025, 1M orders)

https://www.kaggle.com/datasets/limjeongeun/synthetic-u-s-e-commerce-dataset-1m-orders

CSV завантажити в `data/raw/` 

## Файли

| Папка | Що всередині |
|---|---|
| 01_oltp | Схема, завантаження CSV, профайлінг, дерево категорій, індекси |
| 02_analytics | Віконні функції, рекурсивний CTE, GROUP BY CUBE |
| data/raw | CSV з Kaggle (не комітяться)|

## Запуск

```bash
docker compose up -d

docker exec -it stcdp-project-db psql -U project -d project -f //work/01_oltp/01_schema.sql
docker exec -it stcdp-project-db psql -U project -d project -f //work/01_oltp/02_load.sql
docker exec -it stcdp-project-db psql -U project -d project -f //work/01_oltp/04_categories.sql
docker exec -it stcdp-project-db psql -U project -d project -f //work/01_oltp/05_indexes.sql
```

Перевірки й аналітика:

```bash
docker exec -it stcdp-project-db psql -U project -d project -P pager=off -f //work/01_oltp/03_profiling.sql
docker exec -it stcdp-project-db psql -U project -d project -P pager=off -f //work/02_analytics/01_windows.sql
docker exec -it stcdp-project-db psql -U project -d project -P pager=off -f //work/02_analytics/02_hierarchy.sql
docker exec -it stcdp-project-db psql -U project -d project -P pager=off -f //work/02_analytics/03_cube.sql
```
