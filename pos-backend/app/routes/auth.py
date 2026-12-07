"""Endpoint autentikasi: registrasi dan login pengguna (kasir/pemilik)."""
from flask import Blueprint, request, jsonify
from werkzeug.security import generate_password_hash, check_password_hash

from ..db import query, execute
from ..auth_utils import create_token
from ..catalog import add_default_catalog
from ..join_code import find_branch, new_code

bp = Blueprint("auth", __name__, url_prefix="/auth")


def _password(data):
    """Password dari request tanpa spasi di awal/akhir.

    Spasi/enter yang ikut tersalin saat copy-paste membuat login gagal padahal
    password-nya benar, jadi spasi di tepi diabaikan saat daftar maupun login.
    """
    return (data.get("password") or "").strip()


@bp.route("/register", methods=["POST"])
def register():
    data = request.get_json() or {}
    name = data.get("name")
    email = data.get("email")
    password = _password(data)
    role = data.get("role", "kasir")

    if not all([name, email, password]):
        return jsonify({"error": "name, email, dan password wajib diisi"}), 400
    if role not in ("kasir", "pemilik"):
        return jsonify({"error": "role harus 'kasir' atau 'pemilik'"}), 400

    if query("SELECT id FROM users WHERE email=%s", (email,), fetch="one"):
        return jsonify({"error": "Email sudah terdaftar"}), 409

    pw_hash = generate_password_hash(password)
    uid = execute(
        "INSERT INTO users (name, email, password, role) VALUES (%s,%s,%s,%s)",
        (name, email, pw_hash, role),
    )
    return jsonify({"message": "Registrasi berhasil", "user_id": uid}), 201


@bp.route("/register-owner", methods=["POST"])
def register_owner():
    """Pemilik usaha mendaftar sendiri sekaligus membuat cabang pertamanya.

    Body: name, email, password, business_name, address?, phone?,
          sample_menu? (true = isi menu & stok contoh coffee shop)
    Akun langsung aktif; respons berisi token sehingga aplikasi bisa langsung
    masuk ke dashboard pemilik.
    """
    d = request.get_json() or {}
    name = (d.get("name") or "").strip()
    email = (d.get("email") or "").strip().lower()
    password = _password(d)
    business = (d.get("business_name") or "").strip()
    if not all([name, email, password, business]):
        return jsonify({"error": "Nama, email, password, dan nama usaha "
                                 "wajib diisi"}), 400
    if "@" not in email or "." not in email.split("@")[-1]:
        return jsonify({"error": "Format email tidak valid"}), 400
    if len(password) < 6:
        return jsonify({"error": "Password minimal 6 karakter"}), 400
    if query("SELECT id FROM users WHERE email=%s", (email,), fetch="one"):
        return jsonify({"error": "Email sudah terdaftar"}), 409

    uid = execute(
        "INSERT INTO users (name, email, password, role) VALUES (%s,%s,%s,'pemilik')",
        (name, email, generate_password_hash(password)),
    )
    bid = execute(
        "INSERT INTO branches (owner_id, name, address, phone) VALUES (%s,%s,%s,%s)",
        (uid, business[:100], (d.get("address") or "").strip() or None,
         (d.get("phone") or "").strip()[:20] or None),
    )
    new_code(bid)
    if d.get("sample_menu"):
        add_default_catalog(bid)

    user = {"id": uid, "name": name, "email": email, "role": "pemilik",
            "branch_id": None}
    return jsonify({
        "message": "Pendaftaran berhasil",
        "token": create_token(user),
        "user": {**user, "branch_name": None},
    }), 201


@bp.route("/join", methods=["POST"])
def join_branch():
    """Kasir mendaftar sendiri memakai kode cabang dari pemilik.

    Akun dibuat dalam status menunggu persetujuan dan belum bisa login
    sampai pemilik menyetujuinya di halaman cabang.
    """
    d = request.get_json() or {}
    name = (d.get("name") or "").strip()
    email = (d.get("email") or "").strip().lower()
    password = _password(d)
    if not all([name, email, password, d.get("join_code")]):
        return jsonify({"error": "Nama, email, password, dan kode cabang wajib diisi"}), 400
    if len(password) < 6:
        return jsonify({"error": "Password minimal 6 karakter"}), 400
    branch = find_branch(d["join_code"])
    if not branch:
        return jsonify({"error": "Kode cabang tidak ditemukan. Periksa kembali "
                                 "kode dari pemilik."}), 404
    if query("SELECT id FROM users WHERE email=%s", (email,), fetch="one"):
        return jsonify({"error": "Email sudah terdaftar"}), 409
    execute(
        "INSERT INTO users (name, email, password, role, branch_id, is_active, is_pending) "
        "VALUES (%s,%s,%s,'kasir',%s,0,1)",
        (name, email, generate_password_hash(password), branch["id"]),
    )
    return jsonify({"message": "Pendaftaran terkirim. Tunggu persetujuan pemilik.",
                    "branch_name": branch["name"]}), 201


@bp.route("/login", methods=["POST"])
def login():
    data = request.get_json() or {}
    email = (data.get("email") or "").strip()
    raw_password = data.get("password") or ""
    password = raw_password.strip()

    if not all([email, password]):
        return jsonify({"error": "email dan password wajib diisi"}), 400

    user = query("SELECT * FROM users WHERE email=%s", (email,), fetch="one")
    # Password persis seperti diketik tetap diterima (akun lama yang mungkin
    # dibuat dengan spasi di tepi), selain versi tanpa spasi tepi.
    if not user or not (check_password_hash(user["password"], password) or
                        (raw_password != password and
                         check_password_hash(user["password"], raw_password))):
        return jsonify({"error": "Email atau password salah"}), 401
    if user.get("is_pending"):
        return jsonify({"error": "Pendaftaran Anda masih menunggu persetujuan "
                                 "pemilik cabang"}), 403
    if not user["is_active"]:
        return jsonify({"error": "Akun dinonaktifkan oleh pemilik"}), 403

    branch_name = None
    if user["branch_id"]:
        b = query("SELECT name FROM branches WHERE id=%s", (user["branch_id"],), fetch="one")
        branch_name = b["name"] if b else None
    if user["role"] == "kasir" and not user["branch_id"]:
        return jsonify({"error": "Akun kasir belum terhubung ke cabang mana pun"}), 403

    token = create_token(user)
    return jsonify({
        "token": token,
        "user": {"id": user["id"], "name": user["name"],
                 "email": user["email"], "role": user["role"],
                 "branch_id": user["branch_id"], "branch_name": branch_name},
    })
