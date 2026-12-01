"""Endpoint pembayaran.

Menghitung kembalian (K = U - T) untuk pembayaran tunai dan menambahkan
poin loyalitas (L = floor(T / d)) ke pelanggan terdaftar setelah pembayaran
berhasil, serta mengurangi stok bahan baku sesuai resep menu.
Semua operasi dalam satu transaksi basis data.
"""
import math
from flask import Blueprint, request, jsonify, current_app
from werkzeug.exceptions import HTTPException

from ..db import get_connection, query
from ..auth_utils import token_required, ensure_order_access
from ..stock import consume, StockError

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
        # FOR UPDATE: cegah pesanan yang sama dibayar dua kali bersamaan
        cur.execute("SELECT * FROM orders WHERE id=%s FOR UPDATE", (order_id,))
        order = cur.fetchone()
        if not order:
            return jsonify({"error": "Pesanan tidak ditemukan"}), 404
        ensure_order_access(order)
        if order["status"] == "paid":
            return jsonify({"error": "Pesanan sudah dibayar"}), 400
        if order["status"] == "cancelled":
            return jsonify({"error": "Pesanan sudah dibatalkan"}), 400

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

        # 3) Kurangi stok bahan baku sesuai resep (B_j = Σ r_ij × q_i)
        try:
            cogs, low_stock = consume(cur, order_id)
        except StockError as e:
            conn.rollback()
            return jsonify({"error": str(e)}), 400

        # 4) Tambah poin loyalitas bila ada pelanggan terdaftar (L = ⌊T / d⌋)
        points_added = 0
        customer = None
        if order["customer_id"]:
            divisor = current_app.config["POINT_DIVISOR"]
            points_added = int(math.floor(total / divisor))
            cur.execute(
                "UPDATE customers SET loyalty_points = loyalty_points + %s WHERE id=%s",
                (points_added, order["customer_id"]),
            )
            cur.execute("SELECT id, name, loyalty_points FROM customers WHERE id=%s",
                        (order["customer_id"],))
            customer = cur.fetchone()

        cur.execute("UPDATE orders SET cogs=%s, points_added=%s WHERE id=%s",
                    (cogs, points_added, order_id))
        conn.commit()
        return jsonify({
            "payment_id": payment_id,
            "order_id": order_id,
            "method": method,
            "total": total,
            "amount_paid": paid,
            "change": change,
            "loyalty_points_added": points_added,
            "customer": customer,
            "low_stock": low_stock,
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
    """Data struk untuk ditampilkan/dicetak (sama dengan GET /orders/<id>)."""
    from .orders import order_detail
    order = order_detail(order_id)
    if not order:
        return jsonify({"error": "Pesanan tidak ditemukan"}), 404
    return jsonify(order)
