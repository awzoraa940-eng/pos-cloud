-- ============================================================
-- Migrasi 005: resep Mie Goreng
-- Menambah bahan "Mie" dan "Telur" ke stok setiap cabang yang menjual
-- Mie Goreng (bila belum ada), lalu resep 1 porsi = 1 bungkus mie + 1 telur.
-- Aman dijalankan ulang: bahan & resep yang sudah ada tidak digandakan.
-- ============================================================
INSERT INTO inventory (branch_id, name, quantity, unit, minimum_stock, cost_per_unit)
SELECT DISTINCT m.branch_id, 'Mie', 40, 'bungkus', 10, 3500
FROM menu m
WHERE m.name = 'Mie Goreng'
  AND NOT EXISTS (SELECT 1 FROM inventory i
                  WHERE i.branch_id = m.branch_id AND i.name = 'Mie');

INSERT INTO inventory (branch_id, name, quantity, unit, minimum_stock, cost_per_unit)
SELECT DISTINCT m.branch_id, 'Telur', 30, 'butir', 10, 2000
FROM menu m
WHERE m.name = 'Mie Goreng'
  AND NOT EXISTS (SELECT 1 FROM inventory i
                  WHERE i.branch_id = m.branch_id AND i.name = 'Telur');

INSERT IGNORE INTO recipes (menu_id, inventory_id, quantity)
SELECT m.id, i.id, 1
FROM menu m
JOIN inventory i ON i.branch_id = m.branch_id AND i.name IN ('Mie', 'Telur')
WHERE m.name = 'Mie Goreng'
  AND NOT EXISTS (SELECT 1 FROM recipes r WHERE r.menu_id = m.id
                  AND r.inventory_id NOT IN (SELECT id FROM inventory
                                             WHERE name IN ('Mie', 'Telur')));
