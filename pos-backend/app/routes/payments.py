"""Endpoint pembayaran.

Menghitung kembalian (K = U - T) untuk pembayaran tunai dan menambahkan
poin loyalitas (L = floor(T / d)) ke pelanggan terdaftar setelah pembayaran
berhasil. Semua operasi dalam satu transaksi basis data.
"""
import math
from flask import Blueprint, request, jsonify, current_app
from werkzeug.exceptions import HTTPException

from ..db import get_connection, query
from ..auth_utils import token_required, ensure_order_access

bp = Blueprint("payments", __name__, url_prefix="/payments")

VALID_METHODS = ("cash", "qris", "debit_kredit", "transfer_bank")


@bp.route("", methods=["POST"])
@token_required()
def create_payment():
    d = request.get_json() or {}
    order_id = d.get("order_id")
    method = d.get("method")
    amount_paid = d.get("amount_paid")

    if method not in VALID_METHODS:
        return jsonify({"error": f"method harus salah satu dari {VALID_METHODS}"}), 400

    conn = get_connection()
    cur = conn.cursor(dictionary=True)
    try:
        cur.execute("SELECT * FROM orders WHERE id=%s", (order_id,))
        order = cur.fetchone()
        if not order:
            return jsonify({"error": "Pesanan tidak ditemukan"}), 404
        ensure_order_access(order)
        if order["status"] == "paid":
            return jsonify({"error": "Pesanan sudah dibayar"}), 400

        total = float(order["total"])

        # Untuk tunai, uang yang dibayar harus >= total; hitung kembalian
        if method == "cash":
            if amount_paid is None or float(amount_paid) < total:
                return jsonify({"error": "Uang tunai kurang dari total"}), 400
            change = round(float(amount_paid) - total, 2)
            paid = float(amount_paid)
        else:
            # non-tunai dianggap pas
            paid = total
            change = 0.0

        # 1) Catat pembayaran
        cur.execute(
            "INSERT INTO payments (order_id, method, amount_paid, change_amount, status) "
            "VALUES (%s,%s,%s,%s,'success')",
            (order_id, method, paid, change),
        )
        payment_id = cur.lastrowid

        # 2) Tandai order sebagai paid
        cur.execute("UPDATE orders SET status='paid' WHERE id=%s", (order_id,))

        # 3) Tambah poin loyalitas bila ada pelanggan terdaftar
        #    (Pengurangan stok mengikuti resep/RecipeItem pada pengembangan lanjutan.)
        points_added = 0
        if order["customer_id"]:
            divisor = current_app.config["POINT_DIVISOR"]
            points_added = int(math.floor(total / divisor))
            cur.execute(
                "UPDATE customers SET loyalty_points = loyalty_points + %s WHERE id=%s",
                (points_added, order["customer_id"]),
            )

        conn.commit()
        return jsonify({
            "payment_id": payment_id,
            "order_id": order_id,
            "method": method,
            "total": total,
            "amount_paid": paid,
            "change": change,
            "loyalty_points_added": points_added,
            "status": "success",
        }), 201
    except HTTPException:
        conn.rollback()
        raise
    except Exception as e:
        conn.rollback()
        return jsonify({"error": str(e)}), 500
    finally:
        cur.close()
        conn.close()


@bp.route("/<int:order_id>/receipt", methods=["GET"])
@token_required()
def receipt(order_id):
    """Data struk untuk ditampilkan/dicetak."""
    order = query("SELECT * FROM orders WHERE id=%s", (order_id,), fetch="one")
    if not order:
        return jsonify({"error": "Pesanan tidak ditemukan"}), 404
    ensure_order_access(order)
    items = query(
        "SELECT oi.quantity, oi.price, oi.subtotal, m.name "
        "FROM order_items oi LEFT JOIN menu m ON m.id=oi.menu_id "
        "WHERE oi.order_id=%s", (order_id,))
    payment = query("SELECT * FROM payments WHERE order_id=%s ORDER BY id DESC",
                    (order_id,), fetch="one")
    return jsonify({"order": order, "items": items, "payment": payment})
