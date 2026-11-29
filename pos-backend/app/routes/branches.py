"""Endpoint multi-cabang: pemilik mengelola cabang dan akun kasir tiap cabang.

Struktur:  Pemilik (1) ──< Cabang (N) ──< Kasir (N)
Setiap transaksi kasir otomatis tercatat ke cabang kasir tersebut, sehingga
pemilik dapat memantau penjualan per cabang dan per kasir.
"""
from flask import Blueprint, request, jsonify
from werkzeug.security import generate_password_hash

from ..db import query, execute
from ..auth_utils import token_required, get_owned_branch
from ..catalog import copy_catalog

bp = Blueprint("branches", __name__, url_prefix="/branches")


# ------------------------------------------------------------------
# Cabang
# ------------------------------------------------------------------
@bp.route("", methods=["GET"])
@token_required()
def list_branches():
    """Pemilik: semua cabang miliknya. Kasir: cabangnya sendiri."""
    u = request.user
    if u["role"] == "kasir":
        rows = query("SELECT * FROM branches WHERE id=%s", (u["branch_id"],))
    else:
        rows = query(
            "SELECT b.*, "
            " (SELECT COUNT(*) FROM users k WHERE k.branch_id=b.id AND k.role='kasir') "
            "   AS num_cashiers "
            "FROM branches b WHERE b.owner_id=%s ORDER BY b.id", (u["user_id"],))
    return jsonify(rows)


@bp.route("", methods=["POST"])
@token_required(roles=["pemilik"])
def create_branch():
    d = request.get_json() or {}
    if not d.get("name"):
        return jsonify({"error": "Nama cabang wajib diisi"}), 400
    src = d.get("copy_from_branch_id")   # opsional: salin menu & stok cabang lain
    if src:
        get_owned_branch(int(src))
    bid = execute(
        "INSERT INTO branches (owner_id, name, address, phone) VALUES (%s,%s,%s,%s)",
        (request.user["user_id"], d["name"], d.get("address"), d.get("phone")),
    )
    if src:
        copy_catalog(int(src), bid)
    return jsonify({"message": "Cabang ditambahkan", "id": bid}), 201


@bp.route("/<int:branch_id>", methods=["GET"])
@token_required(roles=["pemilik"])
def get_branch(branch_id):
    return jsonify(get_owned_branch(branch_id))


@bp.route("/<int:branch_id>", methods=["PUT"])
@token_required(roles=["pemilik"])
def update_branch(branch_id):
    b = get_owned_branch(branch_id)
    d = request.get_json() or {}
    execute(
        "UPDATE branches SET name=%s, address=%s, phone=%s WHERE id=%s",
        (d.get("name", b["name"]), d.get("address", b["address"]),
         d.get("phone", b["phone"]), branch_id),
    )
    return jsonify({"message": "Cabang diperbarui"})


@bp.route("/<int:branch_id>", methods=["DELETE"])
@token_required(roles=["pemilik"])
def delete_branch(branch_id):
    get_owned_branch(branch_id)
    if query("SELECT id FROM orders WHERE branch_id=%s LIMIT 1", (branch_id,), fetch="one"):
        return jsonify({"error": "Cabang sudah memiliki transaksi sehingga tidak dapat "
                                 "dihapus (riwayat laporan harus tetap utuh)"}), 400
    if query("SELECT id FROM users WHERE branch_id=%s LIMIT 1", (branch_id,), fetch="one"):
        return jsonify({"error": "Pindahkan atau hapus akun kasir cabang ini "
                                 "terlebih dahulu"}), 400
    execute("DELETE FROM branches WHERE id=%s", (branch_id,))
    return jsonify({"message": "Cabang dihapus"})


# ------------------------------------------------------------------
# Akun kasir per cabang
# ------------------------------------------------------------------
@bp.route("/<int:branch_id>/cashiers", methods=["GET"])
@token_required(roles=["pemilik"])
def list_cashiers(branch_id):
    """Daftar kasir di cabang + ringkasan penjualan hari ini (atau ?date=)."""
    get_owned_branch(branch_id)
    date = request.args.get("date")
    date_cond = "DATE(o.order_time) = %s" if date else "DATE(o.order_time) = CURDATE()"
    params = ([date] if date else []) + [branch_id]
    rows = query(
        "SELECT u.id, u.name, u.email, u.is_active, u.created_at, "
        " COALESCE(SUM(o.total),0) AS revenue, COUNT(o.id) AS num_orders, "
        " MAX(o.order_time) AS last_transaction "
        "FROM users u "
        "LEFT JOIN orders o ON o.user_id = u.id AND o.status='paid' "
        f"  AND o.branch_id = u.branch_id AND {date_cond} "
        "WHERE u.branch_id = %s AND u.role = 'kasir' "
        "GROUP BY u.id ORDER BY u.name", params)
    for r in rows:
        r["revenue"] = float(r["revenue"])
    return jsonify(rows)


@bp.route("/<int:branch_id>/cashiers", methods=["POST"])
@token_required(roles=["pemilik"])
def create_cashier(branch_id):
    """Pemilik membuat akun kasir yang langsung terhubung ke cabang ini."""
    get_owned_branch(branch_id)
    d = request.get_json() or {}
    name, email, password = d.get("name"), d.get("email"), d.get("password")
    if not all([name, email, password]):
        return jsonify({"error": "Nama, email, dan password wajib diisi"}), 400
    if len(password) < 6:
        return jsonify({"error": "Password minimal 6 karakter"}), 400
    if query("SELECT id FROM users WHERE email=%s", (email,), fetch="one"):
        return jsonify({"error": "Email sudah terdaftar"}), 409
    uid = execute(
        "INSERT INTO users (name, email, password, role, branch_id) "
        "VALUES (%s,%s,%s,'kasir',%s)",
        (name, email, generate_password_hash(password), branch_id),
    )
    return jsonify({"message": "Akun kasir dibuat", "id": uid}), 201


@bp.route("/<int:branch_id>/cashiers/<int:user_id>", methods=["PUT"])
@token_required(roles=["pemilik"])
def update_cashier(branch_id, user_id):
    """Ubah nama, reset password, aktif/nonaktifkan, atau pindah cabang (branch_id)."""
    get_owned_branch(branch_id)
    k = query("SELECT * FROM users WHERE id=%s AND role='kasir' AND branch_id=%s",
              (user_id, branch_id), fetch="one")
    if not k:
        return jsonify({"error": "Kasir tidak ditemukan di cabang ini"}), 404
    d = request.get_json() or {}

    new_branch = d.get("branch_id", branch_id)
    if new_branch != branch_id:
        get_owned_branch(new_branch)  # cabang tujuan juga harus milik pemilik

    pw_hash = k["password"]
    if d.get("password"):
        if len(d["password"]) < 6:
            return jsonify({"error": "Password minimal 6 karakter"}), 400
        pw_hash = generate_password_hash(d["password"])

    execute(
        "UPDATE users SET name=%s, password=%s, is_active=%s, branch_id=%s WHERE id=%s",
        (d.get("name", k["name"]), pw_hash,
         int(d.get("is_active", k["is_active"])), new_branch, user_id),
    )
    return jsonify({"message": "Akun kasir diperbarui"})
