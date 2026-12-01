"""Endpoint manajemen menu/produk (per cabang).

Kasir hanya melihat menu cabangnya. Pemilik melihat menu semua cabangnya,
atau satu cabang dengan ?branch_id=, dan dapat menambah/mengubah/menghapus.
"""
from flask import Blueprint, request, jsonify

from ..db import query, execute, get_connection
from ..auth_utils import (token_required, branch_scope, ensure_branch_access,
                          owner_target_branch)

bp = Blueprint("menu", __name__, url_prefix="/menu")


def _get_item(menu_id):
    item = query("SELECT * FROM menu WHERE id=%s", (menu_id,), fetch="one")
    if item:
        ensure_branch_access(item["branch_id"])
    return item


@bp.route("", methods=["GET"])
@token_required()
def list_menu():
    scope, params = branch_scope("m.branch_id")
    # portions = jumlah porsi yang masih bisa dibuat dari stok saat ini
    #            (NULL bila menu belum punya resep -> tidak dibatasi stok)
    items = query(
        "SELECT m.*, b.name AS branch_name, p.portions, "
        "COALESCE(p.num_ingredients, 0) AS num_ingredients FROM menu m "
        "JOIN branches b ON b.id = m.branch_id "
        "LEFT JOIN (SELECT r.menu_id, COUNT(*) AS num_ingredients, "
        "  FLOOR(MIN(i.quantity / r.quantity)) AS portions "
        "  FROM recipes r JOIN inventory i ON i.id = r.inventory_id "
        "  WHERE r.quantity > 0 GROUP BY r.menu_id) p ON p.menu_id = m.id "
        f"WHERE {scope} "
        "ORDER BY m.branch_id, m.category, m.name", params)
    for it in items:
        if it["portions"] is not None:
            it["portions"] = max(int(it["portions"]), 0)
    return jsonify(items)


@bp.route("/<int:menu_id>", methods=["GET"])
@token_required()
def get_menu(menu_id):
    item = _get_item(menu_id)
    if not item:
        return jsonify({"error": "Menu tidak ditemukan"}), 404
    return jsonify(item)


@bp.route("", methods=["POST"])
@token_required(roles=["pemilik"])
def create_menu():
    d = request.get_json() or {}
    branch_id = owner_target_branch(d)
    if not d.get("name") or d.get("price") is None:
        return jsonify({"error": "name dan price wajib diisi"}), 400
    mid = execute(
        "INSERT INTO menu (branch_id, name, category, price, description, is_available) "
        "VALUES (%s,%s,%s,%s,%s,%s)",
        (branch_id, d["name"], d.get("category"), d["price"],
         d.get("description"), int(d.get("is_available", 1))),
    )
    return jsonify({"message": "Menu ditambahkan", "id": mid}), 201


@bp.route("/<int:menu_id>", methods=["PUT"])
@token_required(roles=["pemilik"])
def update_menu(menu_id):
    d = request.get_json() or {}
    item = _get_item(menu_id)
    if not item:
        return jsonify({"error": "Menu tidak ditemukan"}), 404
    execute(
        "UPDATE menu SET name=%s, category=%s, price=%s, description=%s, "
        "is_available=%s WHERE id=%s",
        (d.get("name", item["name"]), d.get("category", item["category"]),
         d.get("price", item["price"]), d.get("description", item["description"]),
         int(d.get("is_available", item["is_available"])), menu_id),
    )
    return jsonify({"message": "Menu diperbarui"})


@bp.route("/<int:menu_id>", methods=["DELETE"])
@token_required(roles=["pemilik"])
def delete_menu(menu_id):
    if not _get_item(menu_id):
        return jsonify({"error": "Menu tidak ditemukan"}), 404
    execute("DELETE FROM menu WHERE id=%s", (menu_id,))
    return jsonify({"message": "Menu dihapus"})


# ---------------- Resep (bahan baku per porsi) ----------------
@bp.route("/<int:menu_id>/recipe", methods=["GET"])
@token_required()
def get_recipe(menu_id):
    if not _get_item(menu_id):
        return jsonify({"error": "Menu tidak ditemukan"}), 404
    rows = query(
        "SELECT r.inventory_id, r.quantity, i.name, i.unit, i.quantity AS stock, "
        "i.cost_per_unit FROM recipes r JOIN inventory i ON i.id = r.inventory_id "
        "WHERE r.menu_id=%s ORDER BY i.name", (menu_id,))
    return jsonify(rows)


@bp.route("/<int:menu_id>/recipe", methods=["PUT"])
@token_required(roles=["pemilik"])
def save_recipe(menu_id):
    """Ganti seluruh resep menu: {"items": [{"inventory_id": 1, "quantity": 0.018}]}
    Bahan harus berasal dari cabang yang sama dengan menu."""
    item = _get_item(menu_id)
    if not item:
        return jsonify({"error": "Menu tidak ditemukan"}), 404
    rows = (request.get_json() or {}).get("items", [])
    clean = {}
    for r in rows:
        try:
            inv_id, qty = int(r.get("inventory_id")), float(r.get("quantity"))
        except (TypeError, ValueError):
            return jsonify({"error": "Data resep tidak valid"}), 400
        if qty <= 0:
            return jsonify({"error": "Jumlah bahan harus lebih dari 0"}), 400
        inv = query("SELECT branch_id FROM inventory WHERE id=%s", (inv_id,), fetch="one")
        if not inv or inv["branch_id"] != item["branch_id"]:
            return jsonify({"error": "Bahan harus dari stok cabang yang sama"}), 400
        clean[inv_id] = qty
    conn = get_connection()
    cur = conn.cursor()
    try:
        cur.execute("DELETE FROM recipes WHERE menu_id=%s", (menu_id,))
        for inv_id, qty in clean.items():
            cur.execute("INSERT INTO recipes (menu_id, inventory_id, quantity) "
                        "VALUES (%s,%s,%s)", (menu_id, inv_id, qty))
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        cur.close()
        conn.close()
    return jsonify({"message": "Resep disimpan", "num_ingredients": len(clean)})
