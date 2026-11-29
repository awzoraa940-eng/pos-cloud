-- ============================================================
-- Migrasi: fitur Multi-Cabang (1 pemilik -> banyak cabang -> kasir per cabang)
-- Jalankan SEKALI pada database pos_cloud yang SUDAH ada (data lama tetap aman).
-- Untuk instalasi baru cukup import schema.sql (sudah termasuk perubahan ini).
-- ============================================================
USE pos_cloud;

CREATE TABLE IF NOT EXISTS branches (
    id         INT AUTO_INCREMENT PRIMARY KEY,
    owner_id   INT NOT NULL,
    name       VARCHAR(100) NOT NULL,
    address    VARCHAR(255),
    phone      VARCHAR(20),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (owner_id) REFERENCES users(id) ON DELETE CASCADE
);

ALTER TABLE users
    ADD COLUMN branch_id INT NULL AFTER role,
    ADD COLUMN is_active TINYINT(1) NOT NULL DEFAULT 1 AFTER branch_id,
    ADD CONSTRAINT fk_users_branch
        FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE SET NULL;

ALTER TABLE orders
    ADD COLUMN branch_id INT NULL AFTER user_id,
    ADD CONSTRAINT fk_orders_branch
        FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE RESTRICT;

-- Data lama: buat "Cabang Utama" untuk pemilik pertama, lalu pindahkan
-- semua kasir & transaksi lama ke cabang tersebut agar tetap muncul di laporan.
INSERT INTO branches (owner_id, name)
SELECT id, 'Cabang Utama' FROM users WHERE role = 'pemilik' ORDER BY id LIMIT 1;

SET @cabang_utama = (SELECT MIN(id) FROM branches);
UPDATE users  SET branch_id = @cabang_utama WHERE role = 'kasir' AND branch_id IS NULL;
UPDATE orders SET branch_id = @cabang_utama WHERE branch_id IS NULL;
