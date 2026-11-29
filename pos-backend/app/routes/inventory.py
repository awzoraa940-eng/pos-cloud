"""Endpoint manajemen stok bahan baku (inventory) per cabang."""
from flask import Blueprint, request, jsonify

from ..db import query, execute
from ..auth_utils import (token_required, branch_scope, ensure_branch_access,
                          owner_target_branch)

bp = Blueprint("inventory", __name__, url_prefix="/inventory")


def _get_item(item_id):
    item = query("SELECT * FROM inventory WHERE id=%s", (item_id,), fetch="one")
    if item:
        ensure_branch_access(item["branch_id"])
    return item


def _list(extra=""):
    scope, params = branch_scope("i.branch_id")
    items = query(
        "SELECT i.*, b.name AS branch_name FROM inventory i "
        f"JOIN branches b ON b.id = i.branch_id WHERE {scope} {extra} "
        "ORDER BY i.branch_id, i.name", params)
    for it in items:  # tandai item yang stoknya di bawah batas minimum
        it["low_stock"] = float(it["quantity"]) <= float(it["minimum_stock"])
    return items


@bp.route("", methods=["GET"])
@token_required()
def list_inventory():
    return jsonify(_list())


@bp.route("/alerts", methods=["GET"])
@token_required()
def low_stock_alerts():
    """Daftar bahan baku yang stoknya mendekati / di bawah batas minimum."""
    return jsonify(_list("AND i.quantity <= i.minimum_stock"))


@bp.route("", methods=["POST"])
@token_required(roles=["pemilik"])
def create_inventory():
    d = request.get_json() or {}
    branch_id = owner_target_branch(d)
    if not d.get("name"):
        return jsonify({"error": "Nama bahan wajib diisi"}), 400
    iid = execute(
        "INSERT INTO inventory (branch_id, name, quantity, unit, minimum_stock, "
        "cost_per_unit) VALUES (%s,%s,%s,%s,%s,%s)",
        (branch_id, d["name"], d.get("quantity", 0), d.get("unit"),
         d.get("minimum_stock", 0), d.get("cost_per_unit", 0)),
    )
    return jsonify({"message": "Bahan ditambahkan", "id": iid}), 201


@bp.route("/<int:item_id>", methods=["PUT"])
@token_required(roles=["pemilik"])
def update_inventory(item_id):
    d = request.get_json() or {}
    item = _get_item(item_id)
    if not item:
        return jsonify({"error": "Item tidak ditemukan"}), 404
    execute(
        "UPDATE inventory SET name=%s, quantity=%s, unit=%s, "
        "minimum_stock=%s, cost_per_unit=%s WHERE id=%s",
        (d.get("name", item["name"]), d.get("quantity", item["quantity"]),
         d.get("unit", item["unit"]), d.get("minimum_stock", item["minimum_stock"]),
         d.get("cost_per_unit", item["cost_per_unit"]), item_id),
    )
    return jsonify({"message": "Stok diperbarui"})


@bp.route("/<int:item_id>", methods=["DELETE"])
@token_required(roles=["pemilik"])
def delete_inventory(item_id):
    if not _get_item(item_id):
        return jsonify({"error": "Item tidak ditemukan"}), 404
    execute("DELETE FROM inventory WHERE id=%s", (item_id,))
    return jsonify({"message": "Bahan dihapus"})
