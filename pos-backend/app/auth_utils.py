"""Utilitas autentikasi: token JWT, dekorator proteksi endpoint, dan
pembatasan akses data per cabang (multi-cabang)."""
import datetime
import secrets
from functools import wraps

import jwt
from flask import request, jsonify, current_app, abort, make_response

from .db import query


def create_token(user):
    """Membuat token JWT berisi id, role, cabang, dan masa berlaku (12 jam)."""
    payload = {
        "user_id": user["id"],
        "role": user["role"],
        "branch_id": user.get("branch_id"),
        "exp": datetime.datetime.utcnow() + datetime.timedelta(hours=12),
    }
    return jwt.encode(payload, current_app.config["SECRET_KEY"], algorithm="HS256")


def create_challenge_token(user, jti=None):
    """Token sementara (5 menit) setelah password benar pada akun ber-2FA.
    Hanya bisa ditukar dengan token login lewat POST /auth/login/verify."""
    payload = {
        "user_id": user["id"],
        "purpose": "2fa",
        "jti": jti or secrets.token_hex(8),
        "exp": datetime.datetime.utcnow() + datetime.timedelta(minutes=5),
    }
    return jwt.encode(payload, current_app.config["SECRET_KEY"], algorithm="HS256")


def token_required(roles=None):
    """Dekorator: memastikan request membawa token valid.

    roles : daftar role yang diizinkan, mis. ["pemilik"]. None = semua role login.

    Status akun & cabang dibaca ulang dari basis data setiap request, sehingga
    kasir yang dinonaktifkan / dipindah cabang oleh pemilik langsung berlaku
    tanpa menunggu token kedaluwarsa.
    """
    def decorator(f):
        @wraps(f)
        def wrapper(*args, **kwargs):
            auth = request.headers.get("Authorization", "")
            if not auth.startswith("Bearer "):
                return jsonify({"error": "Token tidak ditemukan"}), 401
            token = auth.split(" ", 1)[1]
            try:
                data = jwt.decode(token, current_app.config["SECRET_KEY"],
                                  algorithms=["HS256"])
            except jwt.ExpiredSignatureError:
                return jsonify({"error": "Token kedaluwarsa"}), 401
            except jwt.InvalidTokenError:
                return jsonify({"error": "Token tidak valid"}), 401
            if data.get("purpose"):          # token tantangan 2FA bukan token login
                return jsonify({"error": "Token tidak valid"}), 401

            user = query("SELECT id, role, branch_id, is_active FROM users WHERE id=%s",
                         (data.get("user_id"),), fetch="one")
            if not user or not user["is_active"]:
                return jsonify({"error": "Akun tidak aktif"}), 401
            data["role"] = user["role"]
            data["branch_id"] = user["branch_id"]

            if roles and data.get("role") not in roles:
                return jsonify({"error": "Akses ditolak untuk peran ini"}), 403

            request.user = data
            return f(*args, **kwargs)
        return wrapper
    return decorator


# ------------------------------------------------------------------
# Pembatasan data per cabang
# ------------------------------------------------------------------
def _forbidden(msg="Akses ditolak untuk cabang ini"):
    abort(make_response(jsonify({"error": msg}), 403))


def owner_branch_ids(owner_id):
    """Daftar id cabang milik seorang pemilik."""
    rows = query("SELECT id FROM branches WHERE owner_id=%s ORDER BY id", (owner_id,))
    return [r["id"] for r in rows]


def get_owned_branch(branch_id):
    """Ambil cabang milik pemilik yang sedang login, atau hentikan dengan 404/403."""
    b = query("SELECT * FROM branches WHERE id=%s", (branch_id,), fetch="one")
    if not b:
        abort(make_response(jsonify({"error": "Cabang tidak ditemukan"}), 404))
    if b["owner_id"] != request.user["user_id"]:
        _forbidden()
    return b


def branch_scope(column="o.branch_id"):
    """Kondisi SQL (str, params) yang membatasi data ke cabang yang boleh diakses.

    - Kasir   : hanya cabangnya sendiri.
    - Pemilik : semua cabang miliknya, atau satu cabang bila ada ?branch_id=.
    """
    u = request.user
    if u["role"] == "kasir":
        if not u.get("branch_id"):
            return "1=0", []
        return f"{column} = %s", [u["branch_id"]]

    ids = owner_branch_ids(u["user_id"])
    req_bid = request.args.get("branch_id", type=int)
    if req_bid is not None:
        if req_bid not in ids:
            _forbidden()
        return f"{column} = %s", [req_bid]
    if not ids:
        return "1=0", []
    return f"{column} IN ({','.join(['%s'] * len(ids))})", ids


def ensure_order_access(order):
    """Kasir hanya boleh mengakses transaksi cabangnya; pemilik hanya cabang miliknya."""
    u = request.user
    if u["role"] == "kasir":
        if order["branch_id"] != u.get("branch_id"):
            _forbidden("Transaksi ini bukan milik cabang Anda")
    elif order["branch_id"] not in owner_branch_ids(u["user_id"]):
        _forbidden("Transaksi ini bukan milik cabang Anda")


def ensure_branch_access(branch_id):
    """Kasir: hanya cabangnya. Pemilik: hanya cabang miliknya."""
    u = request.user
    if u["role"] == "kasir":
        if branch_id != u.get("branch_id"):
            _forbidden()
    elif branch_id not in owner_branch_ids(u["user_id"]):
        _forbidden()


def owner_target_branch(data):
    """Cabang tujuan untuk data baru milik pemilik (wajib ada & miliknya)."""
    bid = data.get("branch_id")
    if not bid:
        abort(make_response(jsonify({"error": "branch_id (cabang) wajib diisi"}), 400))
    get_owned_branch(int(bid))
    return int(bid)
