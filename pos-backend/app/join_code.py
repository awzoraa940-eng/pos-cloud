"""Kode cabang: kasir mendaftar sendiri dengan kode yang dibagikan pemilik.

Kode 8 karakter tanpa huruf/angka yang mirip (0/O, 1/I/L), ditampilkan
sebagai "ABCD-2345". Saat diketik, tanda hubung/spasi/huruf kecil diabaikan.
"""
import re
import secrets

from .db import query, execute

_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
CODE_LEN = 8


def normalize(code):
    return re.sub(r"[^A-Z0-9]", "", (code or "").upper())


def pretty(code):
    return f"{code[:4]}-{code[4:]}" if code else None


def new_code(branch_id):
    """Buat (atau ganti) kode cabang. Kode lama otomatis tidak berlaku."""
    for _ in range(10):
        code = "".join(secrets.choice(_ALPHABET) for _ in range(CODE_LEN))
        if not query("SELECT id FROM branches WHERE join_code=%s", (code,), fetch="one"):
            execute("UPDATE branches SET join_code=%s WHERE id=%s", (code, branch_id))
            return code
    raise RuntimeError("Gagal membuat kode cabang unik")


def ensure_code(branch):
    """Kode cabang yang sudah ada, atau buat baru bila belum punya."""
    return branch.get("join_code") or new_code(branch["id"])


def find_branch(code):
    code = normalize(code)
    if len(code) != CODE_LEN:
        return None
    return query("SELECT id, name FROM branches WHERE join_code=%s", (code,), fetch="one")
