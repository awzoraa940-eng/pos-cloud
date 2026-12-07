"""Endpoint laporan untuk Dashboard pemilik.

Menerapkan model matematis CD 4.6.3:
    Revenue   R    = Σ T_j        (total seluruh transaksi paid pada periode)
    COGS           = Σ (u_k × c_k)
    Gross Profit G = R − COGS

Multi-cabang: semua laporan otomatis dibatasi ke cabang milik pemilik yang
login. Tambahkan ?branch_id= untuk melihat satu cabang saja.
"""
from flask import Blueprint, request, jsonify

from ..db import query
from ..auth_utils import token_required, branch_scope

bp = Blueprint("reports", __name__, url_prefix="/reports")


def _date_cond(column="o.order_time"):
    date = request.args.get("date")
    if date:
        return f"DATE({column}) = %s", [date], date
    return f"DATE({column}) = CURDATE()", [], "today"


@bp.route("/daily", methods=["GET"])
@token_required(roles=["pemilik"])
def daily():
    """Laporan harian. Parameter opsional: ?date=YYYY-MM-DD (default: hari ini),
    ?branch_id= (default: gabungan semua cabang)."""
    scope, sp = branch_scope("o.branch_id")
    dcond, dp, label = _date_cond()
    where = f"o.status='paid' AND {scope} AND {dcond}"
    params = sp + dp

    # Revenue = total transaksi berstatus paid
    rev = query(
        f"SELECT COALESCE(SUM(o.total),0) AS revenue, COUNT(*) AS num_orders "
        f"FROM orders o WHERE {where}", params, fetch="one")

    # Produk terjual (qty per menu)
    products = query(
        f"SELECT m.name, SUM(oi.quantity) AS qty "
        f"FROM order_items oi "
        f"JOIN orders o ON o.id = oi.order_id "
        f"LEFT JOIN menu m ON m.id = oi.menu_id "
        f"WHERE {where} GROUP BY m.name ORDER BY qty DESC", params)

    return jsonify({
        "date": label,
        "branch_id": request.args.get("branch_id", type=int),
        "revenue": float(rev["revenue"]),
        "num_orders": rev["num_orders"],
        "products_sold": products,
    })


@bp.route("/branches", methods=["GET"])
@token_required(roles=["pemilik"])
def per_branch():
    """Ringkasan per cabang (pendapatan, jumlah transaksi, kasir aktif) pada
    tanggal tertentu. Parameter opsional: ?date=YYYY-MM-DD."""
    dcond, dp, label = _date_cond()
    rows = query(
        "SELECT b.id, b.name, b.address, "
        " COALESCE(SUM(o.total),0) AS revenue, COUNT(o.id) AS num_orders, "
        " MAX(o.order_time) AS last_transaction, "
        " (SELECT COUNT(*) FROM users k WHERE k.branch_id=b.id AND k.role='kasir' "
        "    AND k.is_active=1) AS active_cashiers, "
        " (SELECT COUNT(*) FROM users k WHERE k.branch_id=b.id AND k.role='kasir' "
        "    AND k.is_pending=1) AS pending_cashiers "
        "FROM branches b "
        f"LEFT JOIN orders o ON o.branch_id = b.id AND o.status='paid' AND {dcond} "
        "WHERE b.owner_id = %s GROUP BY b.id ORDER BY revenue DESC, b.id",
        dp + [request.user["user_id"]])
    for r in rows:
        r["revenue"] = float(r["revenue"])
    return jsonify({
        "date": label,
        "total_revenue": sum(r["revenue"] for r in rows),
        "total_orders": sum(r["num_orders"] for r in rows),
        "branches": rows,
    })


@bp.route("/profit", methods=["GET"])
@token_required(roles=["pemilik"])
def profit():
    """Ringkasan laba kotor: Revenue, COGS, Gross Profit (akumulatif).
    Parameter opsional: ?branch_id=.

    COGS diambil dari kolom orders.cogs, yaitu biaya bahan baku yang benar-benar
    terpakai menurut resep saat transaksi dibayar (Σ B_j × c_j, lihat stock.py).
    """
    scope, sp = branch_scope("o.branch_id")
    r = query(f"SELECT COALESCE(SUM(o.total),0) AS revenue, "
              f"COALESCE(SUM(o.cogs),0) AS cogs, COUNT(*) AS orders "
              f"FROM orders o WHERE o.status='paid' AND {scope}", sp, fetch="one")
    revenue = round(float(r["revenue"]), 2)
    cogs = round(float(r["cogs"]), 2)
    gross_profit = round(revenue - cogs, 2)

    return jsonify({
        "revenue": revenue,
        "cogs": cogs,
        "gross_profit": gross_profit,
        "gross_margin_percent": round(gross_profit / revenue * 100, 1) if revenue else 0,
        "orders": int(r["orders"]),
        "cogs_source": "resep",
        "formula": "G = R - COGS",
    })
