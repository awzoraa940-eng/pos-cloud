"""Endpoint transaksi (POS inti).

Menerapkan model matematis CD 4.6:
    Subtotal  S = Σ (p_i × q_i)
    Total     T = S × (1 + t)         (t = tarif PPN)
Penambahan poin loyalitas:
    L = ⌊ T / d ⌋                     (d = pembagi poin)
Seluruh operasi (simpan order, simpan item, kurangi stok, tambah poin)
dijalankan dalam SATU transaksi basis data agar konsisten/atomik.
"""
from flask import Blueprint, request, jsonify, current_app

from ..db import get_connection, query
from ..auth_utils import token_required, branch_scope, ensure_order_access
from ..stock import needs_for_order, shortage_message, restore

bp = Blueprint("orders", __name__, url_prefix="/orders")


@bp.route("", methods=["POST"])
@token_required()
def create_order():
    d = request.get_json() or {}
    items = d.get("items", [])
    customer_id = d.get("customer_id")          # boleh None (pelanggan umum)
    user_id = request.user.get("user_id")
    branch_id = request.user.get("branch_id")   # cabang kasir yang login

    if request.user.get("role") != "kasir" or not branch_id:
        return jsonify({"error": "Hanya kasir yang terhubung ke cabang "
                                 "yang dapat membuat transaksi"}), 403
    if not items:
        return jsonify({"error": "items tidak boleh kosong"}), 400
    if customer_id and not query("SELECT id FROM customers WHERE id=%s",
                                 (customer_id,), fetch="one"):
        return jsonify({"error": "Pelanggan tidak ditemukan"}), 404

    tax_rate = current_app.config["TAX_RATE"]

    conn = get_connection()
    cur = conn.cursor(dictionary=True)
    try:
        # 1) Hitung subtotal di sisi server (mencegah manipulasi dari klien)
        subtotal = 0.0
        detail = []
        for it in items:
            menu_id = it.get("menu_id")
            qty = int(it.get("qty", 0))
            if qty <= 0:
                return jsonify({"error": "qty harus > 0"}), 400
            # menu harus milik cabang kasir yang sedang login
            cur.execute("SELECT id, price, is_available FROM menu "
                        "WHERE id=%s AND branch_id=%s", (menu_id, branch_id))
            m = cur.fetchone()
            if not m:
                return jsonify({"error": f"Menu id {menu_id} tidak ditemukan"}), 404
            if not m["is_available"]:
                return jsonify({"error": f"Menu id {menu_id} tidak tersedia"}), 400
            line = float(m["price"]) * qty
            subtotal += line
            detail.append({"menu_id": menu_id, "qty": qty,
                           "price": float(m["price"]), "subtotal": line})

        # 2) Hitung pajak & total  (T = S × (1 + t))
        tax = round(subtotal * tax_rate, 2)
        total = round(subtotal + tax, 2)

        # 3) Simpan header order
        cur.execute(
            "INSERT INTO orders (user_id, branch_id, customer_id, subtotal, tax, "
            "total, status) VALUES (%s,%s,%s,%s,%s,%s,'pending')",
            (user_id, branch_id, customer_id, subtotal, tax, total),
        )
        order_id = cur.lastrowid

        # 4) Simpan detail item
        for ln in detail:
            cur.execute(
                "INSERT INTO order_items (order_id, menu_id, quantity, price, subtotal) "
                "VALUES (%s,%s,%s,%s,%s)",
                (order_id, ln["menu_id"], ln["qty"], ln["price"], ln["subtotal"]),
            )

        # 5) Cek stok bahan sesuai resep (stok baru dikurangi saat dibayar)
        msg = shortage_message(needs_for_order(cur, order_id))
        if msg:
            conn.rollback()
            return jsonify({"error": msg}), 400

        conn.commit()
        return jsonify({
            "order_id": order_id,
            "subtotal": subtotal,
            "tax": tax,
            "total": total,
            "status": "pending",
        }), 201
    except Exception as e:
        conn.rollback()
        return jsonify({"error": str(e)}), 500
    finally:
        cur.close()
        conn.close()


@bp.route("", methods=["GET"])
@token_required()
def list_orders():
    """Daftar transaksi untuk pemantauan & riwayat kasir.

    Parameter opsional: ?branch_id=  ?user_id= (kasir)  ?date=YYYY-MM-DD
    (default hari ini)  ?status=paid|pending|cancelled  ?limit= (default 100).
    Kasir otomatis hanya melihat cabangnya; pemilik melihat cabang miliknya.
    """
    scope, params = branch_scope("o.branch_id")
    conds = [scope]
    date = request.args.get("date")
    if date:
        conds.append("DATE(o.order_time) = %s"); params.append(date)
    else:
        conds.append("DATE(o.order_time) = CURDATE()")
    uid = request.args.get("user_id", type=int)
    if uid:
        conds.append("o.user_id = %s"); params.append(uid)
    status = request.args.get("status")
    if status:
        conds.append("o.status = %s"); params.append(status)
    limit = min(request.args.get("limit", 100, type=int), 500)

    rows = query(
        "SELECT o.id, o.total, o.status, o.order_time, o.branch_id, o.user_id, "
        "o.customer_id, c.name AS customer_name, o.points_added, "
        "b.name AS branch_name, u.name AS cashier_name, p.method AS payment_method "
        "FROM orders o "
        "LEFT JOIN branches b ON b.id = o.branch_id "
        "LEFT JOIN users u ON u.id = o.user_id "
        "LEFT JOIN customers c ON c.id = o.customer_id "
        "LEFT JOIN payments p ON p.id = "
        "(SELECT MAX(id) FROM payments WHERE order_id = o.id) "
        f"WHERE {' AND '.join(conds)} ORDER BY o.order_time DESC, o.id DESC "
        f"LIMIT {limit}",
        params)
    return jsonify(rows)


def order_detail(order_id):
    """Detail lengkap pesanan untuk struk & riwayat: item, pembayaran,
    pelanggan, kasir, cabang, dan info pembatalan. None bila tidak ada."""
    order = query(
        "SELECT o.*, b.name AS branch_name, b.address AS branch_address, "
        "b.phone AS branch_phone, "
        "u.name AS cashier_name, c.name AS customer_name, "
        "c.phone AS customer_phone, c.loyalty_points AS customer_points, "
        "x.name AS cancelled_by_name "
        "FROM orders o "
        "LEFT JOIN branches b ON b.id = o.branch_id "
        "LEFT JOIN users u ON u.id = o.user_id "
        "LEFT JOIN customers c ON c.id = o.customer_id "
        "LEFT JOIN users x ON x.id = o.cancelled_by "
        "WHERE o.id=%s", (order_id,), fetch="one")
    if not order:
        return None
    ensure_order_access(order)
    order["items"] = query(
        "SELECT oi.quantity, oi.price, oi.subtotal, oi.menu_id, "
        "COALESCE(m.name, '(menu dihapus)') AS name "
        "FROM order_items oi LEFT JOIN menu m ON m.id = oi.menu_id "
        "WHERE oi.order_id=%s ORDER BY oi.id", (order_id,))
    order["payment"] = query(
        "SELECT method, amount_paid, change_amount, status, payment_time "
        "FROM payments WHERE order_id=%s ORDER BY id DESC LIMIT 1",
        (order_id,), fetch="one")
    block = _cancel_block_reason(order)
    order["can_cancel"] = block is None
    order["cancel_block_reason"] = block
    return order


def _cancel_block_reason(order):
    """None bila pengguna saat ini boleh membatalkan pesanan; selain itu alasannya."""
    if order["status"] == "cancelled":
        return "Transaksi sudah dibatalkan"
    if request.user.get("role") == "kasir" and order["status"] == "paid":
        # kasir hanya boleh membatalkan transaksi lunas di hari yang sama
        row = query("SELECT DATE(order_time) = CURDATE() AS today FROM orders "
                    "WHERE id=%s", (order["id"],), fetch="one")
        if not row["today"]:
            return ("Kasir hanya bisa membatalkan transaksi hari ini. "
                    "Hubungi pemilik untuk transaksi sebelumnya.")
    return None


@bp.route("/<int:order_id>", methods=["GET"])
@token_required()
def get_order(order_id):
    order = order_detail(order_id)
    if not order:
        return jsonify({"error": "Pesanan tidak ditemukan"}), 404
    return jsonify(order)


@bp.route("/<int:order_id>/cancel", methods=["POST"])
@token_required()
def cancel_order(order_id):
    """Membatalkan pesanan.

    - Belum dibayar : cukup ditandai batal.
    - Sudah dibayar : stok bahan dikembalikan, poin loyalitas pelanggan
      ditarik kembali, pembayaran ditandai 'refunded'. Wajib ada alasan.
      Kasir hanya untuk transaksi hari ini; pemilik kapan saja.
    """
    d = request.get_json(silent=True) or {}
    reason = (d.get("reason") or "").strip()[:255]
    order = query("SELECT * FROM orders WHERE id=%s", (order_id,), fetch="one")
    if not order:
        return jsonify({"error": "Pesanan tidak ditemukan"}), 404
    ensure_order_access(order)
    blocked = _cancel_block_reason(order)
    if blocked:
        return jsonify({"error": blocked}), 400
    paid = order["status"] == "paid"
    if paid and not reason:
        return jsonify({"error": "Alasan pembatalan wajib diisi"}), 400

    conn = get_connection()
    cur = conn.cursor(dictionary=True)
    try:
        # kunci baris pesanan agar tidak dibatalkan dua kali bersamaan
        cur.execute("SELECT status FROM orders WHERE id=%s FOR UPDATE", (order_id,))
        if cur.fetchone()["status"] != order["status"]:
            conn.rollback()
            return jsonify({"error": "Status transaksi berubah, muat ulang"}), 409
        if paid:
            restore(cur, order_id)
            if order["customer_id"] and order["points_added"]:
                cur.execute("UPDATE customers SET loyalty_points = "
                            "GREATEST(loyalty_points - %s, 0) WHERE id=%s",
                            (order["points_added"], order["customer_id"]))
            cur.execute("UPDATE payments SET status='refunded' "
                        "WHERE order_id=%s AND status='success'", (order_id,))
        cur.execute(
            "UPDATE orders SET status='cancelled', cancel_reason=%s, "
            "cancelled_at=NOW(), cancelled_by=%s WHERE id=%s",
            (reason or None, request.user.get("user_id"), order_id))
        conn.commit()
    except Exception as e:
        conn.rollback()
        return jsonify({"error": str(e)}), 500
    finally:
        cur.close()
        conn.close()
    return jsonify({"message": "Transaksi dibatalkan",
                    "stock_restored": paid,
                    "points_removed": (order["points_added"] or 0) if paid else 0})
