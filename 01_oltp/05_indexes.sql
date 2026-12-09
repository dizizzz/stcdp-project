CREATE INDEX IF NOT EXISTS idx_orders_customer_id    ON orders(customer_id);
CREATE INDEX IF NOT EXISTS idx_orders_purchase_ts    ON orders(order_purchase_timestamp);
CREATE INDEX IF NOT EXISTS idx_order_items_product   ON order_items(product_id);
CREATE INDEX IF NOT EXISTS idx_order_items_seller    ON order_items(seller_id);
CREATE INDEX IF NOT EXISTS idx_products_category     ON products(category_id);
CREATE INDEX IF NOT EXISTS idx_customers_unique_id   ON customers(customer_unique_id);
CREATE INDEX IF NOT EXISTS idx_customers_state       ON customers(customer_state);
