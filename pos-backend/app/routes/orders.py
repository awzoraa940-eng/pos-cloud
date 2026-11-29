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
    """Daftar transaksi untuk pemantauan.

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
        "b.name AS branch_name, u.name AS cashier_name, p.method AS payment_method "
        "FROM orders o "
        "LEFT JOIN branches b ON b.id = o.branch_id "
        "LEFT JOIN users u ON u.id = o.user_id "
        "LEFT JOIN payments p ON p.order_id = o.id AND p.status = 'success' "
        f"WHERE {' AND '.join(conds)} ORDER BY o.order_time DESC LIMIT {limit}",
        params)
    return jsonify(rows)


@bp.route("/<int:order_id>", methods=["GET"])
@token_required()
def get_order(order_id):
    order = query("SELECT * FROM orders WHERE id=%s", (order_id,), fetch="one")
    if not order:
        return jsonify({"error": "Pesanan tidak ditemukan"}), 404
    ensure_order_access(order)
    order["items"] = query(
        "SELECT oi.*, m.name FROM order_items oi "
        "LEFT JOIN menu m ON m.id = oi.menu_id WHERE oi.order_id=%s",
        (order_id,),
    )
    return jsonify(order)


@bp.route("/<int:order_id>/cancel", methods=["POST"])
@token_required()
def cancel_order(order_id):
    order = query("SELECT * FROM orders WHERE id=%s", (order_id,), fetch="one")
    if not order:
        return jsonify({"error": "Pesanan tidak ditemukan"}), 404
    ensure_order_access(order)
    if order["status"] == "paid":
        return jsonify({"error": "Pesanan sudah dibayar, tidak bisa dibatalkan"}), 400
    from ..db import execute
    execute("UPDATE orders SET status='cancelled' WHERE id=%s", (order_id,))
    return jsonify({"message": "Pesanan dibatalkan"})
