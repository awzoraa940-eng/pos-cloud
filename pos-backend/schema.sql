-- ============================================================
-- Skema Basis Data: Sistem Informasi POS Berbasis Cloud + CRM
-- Studi kasus: Coffee Shop  (CD 4 - Implementasi)
-- Engine: MySQL 8.x / MariaDB 10.x
-- ============================================================

DROP DATABASE IF EXISTS pos_cloud;
CREATE DATABASE pos_cloud CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE pos_cloud;

-- ------------------------------------------------------------
-- Tabel users : pengguna sistem (kasir & pemilik)
-- ------------------------------------------------------------
CREATE TABLE users (
    id         INT AUTO_INCREMENT PRIMARY KEY,
    name       VARCHAR(100) NOT NULL,
    email      VARCHAR(100) NOT NULL UNIQUE,
    password   VARCHAR(255) NOT NULL,           -- hash, bukan plaintext
    role       ENUM('kasir','pemilik') NOT NULL DEFAULT 'kasir',
    branch_id  INT NULL,                        -- cabang tempat kasir bertugas (NULL utk pemilik)
    is_active  TINYINT(1) NOT NULL DEFAULT 1,   -- pemilik bisa menonaktifkan akun kasir
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ------------------------------------------------------------
-- Tabel branches : cabang milik seorang pemilik (multi-cabang)
-- Satu pemilik -> banyak cabang; satu cabang -> banyak akun kasir.
-- ------------------------------------------------------------
CREATE TABLE branches (
    id         INT AUTO_INCREMENT PRIMARY KEY,
    owner_id   INT NOT NULL,                    -- akun pemilik
    name       VARCHAR(100) NOT NULL,
    address    VARCHAR(255),
    phone      VARCHAR(20),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (owner_id) REFERENCES users(id) ON DELETE CASCADE
);

ALTER TABLE users
    ADD CONSTRAINT fk_users_branch
    FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE SET NULL;

-- ------------------------------------------------------------
-- Tabel customers : data pelanggan + poin loyalitas (modul CRM)
-- ------------------------------------------------------------
CREATE TABLE customers (
    id             INT AUTO_INCREMENT PRIMARY KEY,
    name           VARCHAR(100) NOT NULL,
    phone          VARCHAR(20) UNIQUE,
    email          VARCHAR(100),
    loyalty_points INT NOT NULL DEFAULT 0,
    created_at     TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ------------------------------------------------------------
-- Tabel menu : produk yang dijual
-- ------------------------------------------------------------
CREATE TABLE menu (
    id           INT AUTO_INCREMENT PRIMARY KEY,
    name         VARCHAR(100) NOT NULL,
    category     VARCHAR(50),
    price        DECIMAL(12,2) NOT NULL,
    description  VARCHAR(255),
    is_available TINYINT(1) NOT NULL DEFAULT 1,
    created_at   TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ------------------------------------------------------------
-- Tabel inventory : stok bahan baku
-- ------------------------------------------------------------
CREATE TABLE inventory (
    id            INT AUTO_INCREMENT PRIMARY KEY,
    name          VARCHAR(100) NOT NULL,
    quantity      DECIMAL(12,2) NOT NULL DEFAULT 0,
    unit          VARCHAR(20),
    minimum_stock DECIMAL(12,2) NOT NULL DEFAULT 0,
    cost_per_unit DECIMAL(12,2) NOT NULL DEFAULT 0,  -- untuk perhitungan COGS
    updated_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

-- ------------------------------------------------------------
-- Tabel orders : header transaksi
-- ------------------------------------------------------------
CREATE TABLE orders (
    id           INT AUTO_INCREMENT PRIMARY KEY,
    user_id      INT,                              -- kasir yang melayani
    branch_id    INT,                              -- cabang tempat transaksi terjadi
    customer_id  INT,                              -- pelanggan (boleh NULL/umum)
    subtotal     DECIMAL(12,2) NOT NULL DEFAULT 0,
    tax          DECIMAL(12,2) NOT NULL DEFAULT 0,
    total        DECIMAL(12,2) NOT NULL DEFAULT 0,
    status       ENUM('pending','paid','cancelled') NOT NULL DEFAULT 'pending',
    order_time   TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id)     REFERENCES users(id)     ON DELETE SET NULL,
    FOREIGN KEY (branch_id)   REFERENCES branches(id)  ON DELETE RESTRICT,
    FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE SET NULL
);

-- ------------------------------------------------------------
-- Tabel order_items : detail item per transaksi
-- ------------------------------------------------------------
CREATE TABLE order_items (
    id        INT AUTO_INCREMENT PRIMARY KEY,
    order_id  INT NOT NULL,
    menu_id   INT,
    quantity  INT NOT NULL,
    price     DECIMAL(12,2) NOT NULL,              -- harga saat transaksi
    subtotal  DECIMAL(12,2) NOT NULL,
    FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE,
    FOREIGN KEY (menu_id)  REFERENCES menu(id)   ON DELETE SET NULL
);

-- ------------------------------------------------------------
-- Tabel payments : pembayaran transaksi
-- ------------------------------------------------------------
CREATE TABLE payments (
    id             INT AUTO_INCREMENT PRIMARY KEY,
    order_id       INT NOT NULL,
    method         ENUM('cash','qris','debit_kredit','transfer_bank') NOT NULL,
    amount_paid    DECIMAL(12,2) NOT NULL,
    change_amount  DECIMAL(12,2) NOT NULL DEFAULT 0,
    status         ENUM('pending','success','failed') NOT NULL DEFAULT 'success',
    payment_time   TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE
);

-- ============================================================
-- DATA AWAL (SEED)
-- ============================================================

-- Pengguna (password di-hash oleh script seed.py; baris ini placeholder
-- bila ingin diisi manual lihat README -> jalankan seed.py)

-- Menu (mengacu tampilan UI pada CD 3)
INSERT INTO menu (name, category, price, description, is_available) VALUES
('Ice Americano',  'Minuman',  15000, 'Espresso dengan air dingin', 1),
('Red Velvet',     'Minuman',  23000, 'Minuman red velvet',         1),
('Kentang Goreng', 'Makanan',  14000, 'Kentang goreng renyah',      1),
('Roti isi Daging','Makanan',  20000, 'Roti dengan isian daging',   1),
('Espresso',       'Minuman',  18000, 'Espresso murni',             1),
('Matcha Latte',   'Minuman',  25000, 'Latte rasa matcha',          1),
('Mie Goreng',     'Makanan',  22000, 'Mie goreng spesial',         1),
('Jus Mangga',     'Minuman',  17000, 'Jus mangga segar',           1);

-- Inventory (bahan baku)
INSERT INTO inventory (name, quantity, unit, minimum_stock, cost_per_unit) VALUES
('Biji Arabika', 10, 'kg',  2, 120000),
('Biji Robusta', 10, 'kg',  2,  90000),
('Gula',         10, 'kg',  2,  14000),
('Susu',         10, 'liter',2, 18000),
('Roti',         10, 'pcs', 5,   3000),
('Patty Daging', 10, 'pcs', 5,   8000),
('Kentang',      10, 'kg',  2,  16000);

-- Pelanggan contoh (modul CRM)
INSERT INTO customers (name, phone, email, loyalty_points) VALUES
('Budi Santoso', '081234567890', 'budi@email.com', 0),
('Siti Aminah',  '081298765432', 'siti@email.com', 0);
