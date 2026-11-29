-- ============================================================
-- Migrasi: menu & stok bahan baku PER CABANG
-- Jalankan SEKALI pada database yang sudah memakai 001_multi_cabang.sql.
-- (Atau jalankan: python migrate.py)
--
-- Menu & stok lama (yang tadinya dipakai bersama) diberikan ke cabang
-- pertama, lalu DISALIN ke setiap cabang lain, sehingga semua cabang
-- tetap punya menu yang sama seperti sebelumnya. Setelah itu pemilik
-- bebas mengubah menu tiap cabang masing-masing.
-- ============================================================

ALTER TABLE menu      ADD COLUMN branch_id INT NULL AFTER id;
ALTER TABLE inventory ADD COLUMN branch_id INT NULL AFTER id;

SET @cabang_pertama = (SELECT MIN(id) FROM branches);
UPDATE menu      SET branch_id = @cabang_pertama WHERE branch_id IS NULL;
UPDATE inventory SET branch_id = @cabang_pertama WHERE branch_id IS NULL;

INSERT INTO menu (branch_id, name, category, price, description, is_available)
SELECT b.id, m.name, m.category, m.price, m.description, m.is_available
FROM branches b JOIN menu m ON m.branch_id = @cabang_pertama
WHERE b.id <> @cabang_pertama;

INSERT INTO inventory (branch_id, name, quantity, unit, minimum_stock, cost_per_unit)
SELECT b.id, i.name, i.quantity, i.unit, i.minimum_stock, i.cost_per_unit
FROM branches b JOIN inventory i ON i.branch_id = @cabang_pertama
WHERE b.id <> @cabang_pertama;

ALTER TABLE menu MODIFY branch_id INT NOT NULL,
    ADD CONSTRAINT fk_menu_branch FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE;
ALTER TABLE inventory MODIFY branch_id INT NOT NULL,
    ADD CONSTRAINT fk_inventory_branch FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE CASCADE;
