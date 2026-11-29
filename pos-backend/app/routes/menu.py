"""Endpoint manajemen menu/produk (per cabang).

Kasir hanya melihat menu cabangnya. Pemilik melihat menu semua cabangnya,
atau satu cabang dengan ?branch_id=, dan dapat menambah/mengubah/menghapus.
"""
from flask import Blueprint, request, jsonify

from ..db import query, execute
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
    items = query(
        "SELECT m.*, b.name AS branch_name FROM menu m "
        f"JOIN branches b ON b.id = m.branch_id WHERE {scope} "
        "ORDER BY m.branch_id, m.category, m.name", params)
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
