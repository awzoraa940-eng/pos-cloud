"""Endpoint modul CRM: data pelanggan, poin loyalitas, dan riwayat belanja.

Pelanggan berlaku di semua cabang: poin yang didapat di satu cabang bisa
dilihat di cabang lain milik usaha yang sama.
"""
import re

from flask import Blueprint, request, jsonify

from ..db import query, execute
from ..auth_utils import token_required

bp = Blueprint("customers", __name__, url_prefix="/customers")

# Ringkasan belanja tiap pelanggan (hanya transaksi lunas)
_STATS = (
    "SELECT c.*, COUNT(o.id) AS visits, COALESCE(SUM(o.total), 0) AS total_spent, "
    "MAX(o.order_time) AS last_visit FROM customers c "
    "LEFT JOIN orders o ON o.customer_id = c.id AND o.status = 'paid' "
)


def _clean(d):
    """Validasi & rapikan input pelanggan. Mengembalikan (data, error)."""
    name = (d.get("name") or "").strip()
    phone = re.sub(r"[^0-9+]", "", d.get("phone") or "") or None
    email = (d.get("email") or "").strip() or None
    if not name:
        return None, "Nama pelanggan wajib diisi"
    if phone and not re.fullmatch(r"\+?\d{8,15}", phone):
        return None, "Nomor HP tidak valid (8-15 digit)"
    if email and not re.fullmatch(r"[^@\s]+@[^@\s]+\.[^@\s]+", email):
        return None, "Format email tidak valid"
    return {"name": name[:100], "phone": phone, "email": email}, None


@bp.route("", methods=["GET"])
@token_required()
def list_customers():
    """Daftar pelanggan. ?q= mencari nama / nomor HP. ?limit= (default 100)."""
    q = (request.args.get("q") or "").strip()
    limit = min(request.args.get("limit", 100, type=int), 500)
    where, params = "", []
    if q:
        where = "WHERE c.name LIKE %s OR c.phone LIKE %s "
        params = [f"%{q}%", f"%{re.sub(r'[^0-9]', '', q) or q}%"]
    rows = query(_STATS + where +
                 f"GROUP BY c.id ORDER BY c.name LIMIT {limit}", params)
    return jsonify(rows)


@bp.route("", methods=["POST"])
@token_required()
def create_customer():
    data, err = _clean(request.get_json() or {})
    if err:
        return jsonify({"error": err}), 400
    if data["phone"] and query("SELECT id FROM customers WHERE phone=%s",
                               (data["phone"],), fetch="one"):
        return jsonify({"error": "Nomor HP sudah terdaftar"}), 409
    cid = execute(
        "INSERT INTO customers (name, phone, email) VALUES (%s,%s,%s)",
        (data["name"], data["phone"], data["email"]),
    )
    c = query("SELECT * FROM customers WHERE id=%s", (cid,), fetch="one")
    return jsonify({"message": "Pelanggan terdaftar", "id": cid, "customer": c}), 201


@bp.route("/<int:customer_id>", methods=["GET"])
@token_required()
def get_customer(customer_id):
    c = query(_STATS + "WHERE c.id=%s GROUP BY c.id", (customer_id,), fetch="one")
    if not c:
        return jsonify({"error": "Pelanggan tidak ditemukan"}), 404
    return jsonify(c)


@bp.route("/<int:customer_id>", methods=["PUT"])
@token_required()
def update_customer(customer_id):
    if not query("SELECT id FROM customers WHERE id=%s", (customer_id,), fetch="one"):
        return jsonify({"error": "Pelanggan tidak ditemukan"}), 404
    data, err = _clean(request.get_json() or {})
    if err:
        return jsonify({"error": err}), 400
    if data["phone"] and query("SELECT id FROM customers WHERE phone=%s AND id<>%s",
                               (data["phone"], customer_id), fetch="one"):
        return jsonify({"error": "Nomor HP sudah dipakai pelanggan lain"}), 409
    execute("UPDATE customers SET name=%s, phone=%s, email=%s WHERE id=%s",
            (data["name"], data["phone"], data["email"], customer_id))
    return jsonify({"message": "Data pelanggan diperbarui"})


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
    """Riwayat belanja pelanggan di semua cabang (terbaru dulu, maks. 100)."""
    rows = query(
        "SELECT o.id, o.total, o.status, o.order_time, o.points_added, "
        "b.name AS branch_name, "
        "(SELECT COALESCE(SUM(quantity), 0) FROM order_items WHERE order_id=o.id) "
        "AS num_items "
        "FROM orders o LEFT JOIN branches b ON b.id = o.branch_id "
        "WHERE o.customer_id=%s AND o.status <> 'pending' "
        "ORDER BY o.order_time DESC, o.id DESC LIMIT 100",
        (customer_id,),
    )
    return jsonify(rows)
