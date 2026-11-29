"""Endpoint manajemen stok bahan baku (inventory)."""
from flask import Blueprint, request, jsonify

from ..db import query, execute
from ..auth_utils import token_required

bp = Blueprint("inventory", __name__, url_prefix="/inventory")


@bp.route("", methods=["GET"])
@token_required()
def list_inventory():
    items = query("SELECT * FROM inventory ORDER BY id")
    # tandai item yang stoknya di bawah batas minimum
    for it in items:
        it["low_stock"] = float(it["quantity"]) <= float(it["minimum_stock"])
    return jsonify(items)


@bp.route("/<int:item_id>", methods=["PUT"])
@token_required(roles=["pemilik"])
def update_inventory(item_id):
    d = request.get_json() or {}
    item = query("SELECT * FROM inventory WHERE id=%s", (item_id,), fetch="one")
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


@bp.route("/alerts", methods=["GET"])
@token_required()
def low_stock_alerts():
    """Daftar bahan baku yang stoknya mendekati / di bawah batas minimum."""
    items = query("SELECT * FROM inventory WHERE quantity <= minimum_stock")
    return jsonify(items)
