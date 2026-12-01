"""Pengurangan stok bahan baku berdasarkan resep menu.

Kebutuhan bahan untuk satu transaksi:
    B_j = Σ_i ( r_ij × q_i )
    r_ij = jumlah bahan j untuk 1 porsi menu i (tabel recipes)
    q_i  = jumlah porsi menu i yang dibeli
COGS transaksi = Σ_j ( B_j × c_j ),  c_j = harga bahan per satuan.

Semua fungsi menerima cursor (dictionary=True) dari transaksi basis data
yang sedang berjalan, sehingga stok, pesanan, dan pembayaran tetap atomik.
"""


class StockError(Exception):
    """Stok bahan tidak cukup untuk transaksi."""


def _fmt(v):
    v = float(v)
    return f"{v:g}"


def needs_for_order(cur, order_id):
    """Kebutuhan bahan (B_j) untuk satu pesanan beserta stok saat ini."""
    cur.execute(
        "SELECT i.id, i.name, i.unit, i.quantity, i.minimum_stock, i.cost_per_unit, "
        "SUM(r.quantity * oi.quantity) AS need "
        "FROM order_items oi "
        "JOIN recipes r ON r.menu_id = oi.menu_id "
        "JOIN inventory i ON i.id = r.inventory_id "
        "WHERE oi.order_id = %s GROUP BY i.id", (order_id,))
    return cur.fetchall()


def shortage_message(rows):
    """Pesan bila ada bahan yang kurang; None bila semua cukup."""
    kurang = [r for r in rows if float(r["need"]) > float(r["quantity"])]
    if not kurang:
        return None
    def amount(v, unit):
        return f"{_fmt(v)} {unit}" if unit else _fmt(v)
    parts = [f"{r['name']} (butuh {amount(r['need'], r['unit'])}, "
             f"sisa {amount(r['quantity'], r['unit'])})" for r in kurang]
    return "Stok bahan tidak cukup: " + "; ".join(parts)


def consume(cur, order_id):
    """Kurangi stok sesuai resep & catat pemakaian. Mengembalikan
    (cogs, daftar nama bahan yang kini di bawah batas minimum).
    Melempar StockError bila stok tidak cukup (transaksi harus di-rollback)."""
    rows = needs_for_order(cur, order_id)
    cogs = 0.0
    for r in rows:
        need = float(r["need"])
        # UPDATE bersyarat: aman dari dua kasir yang membayar bersamaan
        cur.execute("UPDATE inventory SET quantity = quantity - %s "
                    "WHERE id = %s AND quantity >= %s", (need, r["id"], need))
        if cur.rowcount == 0:
            cur.execute("SELECT quantity FROM inventory WHERE id=%s", (r["id"],))
            r["quantity"] = cur.fetchone()["quantity"]
            raise StockError(shortage_message([r]) or "Stok bahan tidak cukup")
        cost = round(need * float(r["cost_per_unit"]), 2)
        cogs += cost
        cur.execute("INSERT INTO order_stock_usage (order_id, inventory_id, quantity, cost) "
                    "VALUES (%s,%s,%s,%s)", (order_id, r["id"], need, cost))
    low = []
    if rows:
        ids = [r["id"] for r in rows]
        cur.execute("SELECT name FROM inventory WHERE id IN (%s) "
                    "AND quantity <= minimum_stock ORDER BY name"
                    % ",".join(["%s"] * len(ids)), ids)
        low = [x["name"] for x in cur.fetchall()]
    return round(cogs, 2), low


def restore(cur, order_id):
    """Kembalikan stok yang terpakai oleh pesanan (saat transaksi dibatalkan)."""
    cur.execute("SELECT inventory_id, quantity FROM order_stock_usage "
                "WHERE order_id=%s AND inventory_id IS NOT NULL", (order_id,))
    for u in cur.fetchall():
        cur.execute("UPDATE inventory SET quantity = quantity + %s WHERE id=%s",
                    (u["quantity"], u["inventory_id"]))
    cur.execute("DELETE FROM order_stock_usage WHERE order_id=%s", (order_id,))
