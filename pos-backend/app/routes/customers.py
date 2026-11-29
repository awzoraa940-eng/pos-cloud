"""Endpoint modul CRM: data pelanggan dan poin loyalitas."""
from flask import Blueprint, request, jsonify

from ..db import query, execute
from ..auth_utils import token_required

bp = Blueprint("customers", __name__, url_prefix="/customers")


@bp.route("", methods=["GET"])
@token_required()
def list_customers():
    return jsonify(query("SELECT * FROM customers ORDER BY id"))


@bp.route("", methods=["POST"])
@token_required()
def create_customer():
    d = request.get_json() or {}
    if not d.get("name"):
        return jsonify({"error": "name wajib diisi"}), 400
    if d.get("phone") and query("SELECT id FROM customers WHERE phone=%s",
                                (d["phone"],), fetch="one"):
        return jsonify({"error": "Nomor telepon sudah terdaftar"}), 409
    cid = execute(
        "INSERT INTO customers (name, phone, email) VALUES (%s,%s,%s)",
        (d["name"], d.get("phone"), d.get("email")),
    )
    return jsonify({"message": "Pelanggan terdaftar", "id": cid}), 201


@bp.route("/<int:customer_id>", methods=["GET"])
@token_required()
def get_customer(customer_id):
    c = query("SELECT * FROM customers WHERE id=%s", (customer_id,), fetch="one")
    if not c:
        return jsonify({"error": "Pelanggan tidak ditemukan"}), 404
    return jsonify(c)


@bp.route("/<int:customer_id>/points", methods=["GET"])
@token_required()
def get_points(customer_id):
    c = query("SELECT id, name, loyalty_points FROM customers WHERE id=%s",
              (customer_id,), fetch="one")
    if not c:
        return jsonify({"error": "Pelanggan tidak ditemukan"}), 404
    return jsonify(c)


@bp.route("/<int:customer_id>/history", methods=["GET"])
@token_required()
def get_history(customer_id):
    """Riwayat pembelian pelanggan (transaksi yang sudah dibayar)."""
    rows = query(
        "SELECT id, total, status, order_time FROM orders "
        "WHERE customer_id=%s ORDER BY order_time DESC",
        (customer_id,),
    )
    return jsonify(rows)
