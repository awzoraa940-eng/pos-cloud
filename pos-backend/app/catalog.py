"""Menu & stok bahan baku per cabang: data bawaan dan penyalinan antar cabang."""
from .db import execute

# Menu & stok bawaan untuk cabang coffee shop (mengacu tampilan UI pada CD 3)
MENU_DEFAULT = [
    ("Ice Americano",   "Minuman", 15000, "Espresso dengan air dingin"),
    ("Red Velvet",      "Minuman", 23000, "Minuman red velvet"),
    ("Kentang Goreng",  "Makanan", 14000, "Kentang goreng renyah"),
    ("Roti isi Daging", "Makanan", 20000, "Roti dengan isian daging"),
    ("Espresso",        "Minuman", 18000, "Espresso murni"),
    ("Matcha Latte",    "Minuman", 25000, "Latte rasa matcha"),
    ("Mie Goreng",      "Makanan", 22000, "Mie goreng spesial"),
    ("Jus Mangga",      "Minuman", 17000, "Jus mangga segar"),
]
STOK_DEFAULT = [
    ("Biji Arabika", 10, "kg", 2, 120000),
    ("Biji Robusta", 10, "kg", 2, 90000),
    ("Gula",         10, "kg", 2, 14000),
    ("Susu",         10, "liter", 2, 18000),
    ("Roti",         10, "pcs", 5, 3000),
    ("Patty Daging", 10, "pcs", 5, 8000),
    ("Kentang",      10, "kg", 2, 16000),
    ("Mie",          40, "bungkus", 10, 3500),
    ("Telur",        30, "butir", 10, 2000),
]
# Resep 1 porsi: menu -> [(bahan, jumlah dalam satuan bahan)].
# Menu tanpa resep tidak mengurangi stok.
RESEP_DEFAULT = {
    "Ice Americano":   [("Biji Arabika", 0.018)],
    "Espresso":        [("Biji Arabika", 0.018)],
    "Red Velvet":      [("Susu", 0.2), ("Gula", 0.02)],
    "Matcha Latte":    [("Susu", 0.2), ("Gula", 0.015)],
    "Jus Mangga":      [("Gula", 0.02)],
    "Kentang Goreng":  [("Kentang", 0.2)],
    "Roti isi Daging": [("Roti", 1), ("Patty Daging", 1)],
    "Mie Goreng":      [("Mie", 1), ("Telur", 1)],
}


def add_default_catalog(branch_id):
    for name, cat, price, desc in MENU_DEFAULT:
        execute("INSERT INTO menu (branch_id, name, category, price, description) "
                "VALUES (%s,%s,%s,%s,%s)", (branch_id, name, cat, price, desc))
    for name, qty, unit, minimum, cost in STOK_DEFAULT:
        execute("INSERT INTO inventory (branch_id, name, quantity, unit, minimum_stock, "
                "cost_per_unit) VALUES (%s,%s,%s,%s,%s,%s)",
                (branch_id, name, qty, unit, minimum, cost))
    for menu, bahan in RESEP_DEFAULT.items():
        for nama_bahan, qty in bahan:
            execute(
                "INSERT IGNORE INTO recipes (menu_id, inventory_id, quantity) "
                "SELECT m.id, i.id, %s FROM menu m JOIN inventory i "
                "ON i.branch_id = m.branch_id AND i.name = %s "
                "WHERE m.branch_id = %s AND m.name = %s",
                (qty, nama_bahan, branch_id, menu))


def copy_catalog(src_branch_id, dst_branch_id):
    """Salin seluruh menu, daftar stok, dan resep dari satu cabang ke cabang lain."""
    execute(
        "INSERT INTO menu (branch_id, name, category, price, description, is_available) "
        "SELECT %s, name, category, price, description, is_available "
        "FROM menu WHERE branch_id=%s ORDER BY id", (dst_branch_id, src_branch_id))
    execute(
        "INSERT INTO inventory (branch_id, name, quantity, unit, minimum_stock, cost_per_unit) "
        "SELECT %s, name, quantity, unit, minimum_stock, cost_per_unit "
        "FROM inventory WHERE branch_id=%s ORDER BY id", (dst_branch_id, src_branch_id))
    # resep: cocokkan menu & bahan cabang tujuan berdasarkan nama
    execute(
        "INSERT IGNORE INTO recipes (menu_id, inventory_id, quantity) "
        "SELECT md.id, idst.id, r.quantity FROM recipes r "
        "JOIN menu ms ON ms.id = r.menu_id AND ms.branch_id = %s "
        "JOIN inventory isrc ON isrc.id = r.inventory_id "
        "JOIN menu md ON md.branch_id = %s AND md.name = ms.name "
        "JOIN inventory idst ON idst.branch_id = %s AND idst.name = isrc.name",
        (src_branch_id, dst_branch_id, dst_branch_id))
