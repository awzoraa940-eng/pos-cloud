-- ============================================================
-- Migrasi 004: resep menu (stok berkurang otomatis), pembatalan
-- transaksi, dan pencatatan poin per transaksi (CRM).
-- ============================================================

-- Resep: bahan baku yang dipakai untuk 1 porsi menu.
-- quantity memakai satuan bahan (kg, liter, pcs), mis. 0.018 kg kopi.
CREATE TABLE recipes (
    id           INT AUTO_INCREMENT PRIMARY KEY,
    menu_id      INT NOT NULL,
    inventory_id INT NOT NULL,
    quantity     DECIMAL(12,3) NOT NULL,
    UNIQUE KEY uq_recipe (menu_id, inventory_id),
    FOREIGN KEY (menu_id)      REFERENCES menu(id)      ON DELETE CASCADE,
    FOREIGN KEY (inventory_id) REFERENCES inventory(id) ON DELETE CASCADE
);

-- Bahan yang benar-benar terpakai oleh tiap transaksi (dasar COGS dan
-- untuk mengembalikan stok bila transaksi dibatalkan).
CREATE TABLE order_stock_usage (
    id            INT AUTO_INCREMENT PRIMARY KEY,
    order_id      INT NOT NULL,
    inventory_id  INT,
    quantity      DECIMAL(12,3) NOT NULL,
    cost          DECIMAL(12,2) NOT NULL DEFAULT 0,
    FOREIGN KEY (order_id)     REFERENCES orders(id)    ON DELETE CASCADE,
    FOREIGN KEY (inventory_id) REFERENCES inventory(id) ON DELETE SET NULL
);

ALTER TABLE orders
    ADD COLUMN cogs          DECIMAL(12,2) NOT NULL DEFAULT 0 AFTER total,
    ADD COLUMN points_added  INT NOT NULL DEFAULT 0 AFTER cogs,
    ADD COLUMN cancel_reason VARCHAR(255) NULL,
    ADD COLUMN cancelled_at  TIMESTAMP NULL,
    ADD COLUMN cancelled_by  INT NULL;

ALTER TABLE payments
    MODIFY status ENUM('pending','success','failed','refunded') NOT NULL DEFAULT 'success';

-- Resep bawaan untuk menu coffee shop yang sudah ada (dicocokkan per cabang
-- berdasarkan nama menu & nama bahan). Menu tanpa resep tidak mengurangi stok.
INSERT IGNORE INTO recipes (menu_id, inventory_id, quantity)
SELECT m.id, i.id, r.qty
FROM menu m
JOIN inventory i ON i.branch_id = m.branch_id
JOIN (
    SELECT 'Ice Americano' AS menu, 'Biji Arabika' AS bahan, 0.018 AS qty
    UNION ALL SELECT 'Espresso',        'Biji Arabika', 0.018
    UNION ALL SELECT 'Red Velvet',      'Susu',         0.200
    UNION ALL SELECT 'Red Velvet',      'Gula',         0.020
    UNION ALL SELECT 'Matcha Latte',    'Susu',         0.200
    UNION ALL SELECT 'Matcha Latte',    'Gula',         0.015
    UNION ALL SELECT 'Jus Mangga',      'Gula',         0.020
    UNION ALL SELECT 'Kentang Goreng',  'Kentang',      0.200
    UNION ALL SELECT 'Roti isi Daging', 'Roti',         1
    UNION ALL SELECT 'Roti isi Daging', 'Patty Daging', 1
) r ON r.menu = m.name AND r.bahan = i.name;
