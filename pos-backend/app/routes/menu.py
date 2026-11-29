"""Endpoint manajemen menu/produk."""
from flask import Blueprint, request, jsonify

from ..db import query, execute
from ..auth_utils import token_required

bp = Blueprint("menu", __name__, url_prefix="/menu")


@bp.route("", methods=["GET"])
@token_required()
def list_menu():
    items = query("SELECT * FROM menu ORDER BY id")
    return jsonify(items)


@bp.route("/<int:menu_id>", methods=["GET"])
@token_required()
def get_menu(menu_id):
    item = query("SELECT * FROM menu WHERE id=%s", (menu_id,), fetch="one")
    if not item:
        return jsonify({"error": "Menu tidak ditemukan"}), 404
    return jsonify(item)


@bp.route("", methods=["POST"])
@token_required(roles=["pemilik"])
def create_menu():
    d = request.get_json() or {}
    if not d.get("name") or d.get("price") is None:
        return jsonify({"error": "name dan price wajib diisi"}), 400
    mid = execute(
        "INSERT INTO menu (name, category, price, description, is_available) "
        "VALUES (%s,%s,%s,%s,%s)",
        (d["name"], d.get("category"), d["price"],
         d.get("description"), int(d.get("is_available", 1))),
    )
    return jsonify({"message": "Menu ditambahkan", "id": mid}), 201


@bp.route("/<int:menu_id>", methods=["PUT"])
@token_required(roles=["pemilik"])
def update_menu(menu_id):
    d = request.get_json() or {}
    item = query("SELECT * FROM menu WHERE id=%s", (menu_id,), fetch="one")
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
    execute("DELETE FROM menu WHERE id=%s", (menu_id,))
    return jsonify({"message": "Menu dihapus"})
