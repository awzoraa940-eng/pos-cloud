"""Membuat seluruh tabel + data awal (menu, stok, pelanggan) dari schema.sql
ke database yang sedang dikonfigurasi (.env / DATABASE_URL).

Berguna di server cloud, di mana nama database sudah ditentukan penyedia
dan akun tidak boleh membuat/menghapus database.

    python init_db.py           -> buat tabel (gagal bila tabel sudah ada)
    python init_db.py --reset   -> HAPUS semua tabel lalu buat ulang
Lanjutkan dengan: python seed.py
"""
import re
import sys

from app.db import get_connection

TABLES = ["payments", "order_items", "orders", "inventory", "menu",
          "customers", "branches", "users"]


def statements():
    sql = open("schema.sql", encoding="utf-8").read()
    sql = re.sub(r"--[^\n]*", "", sql)  # buang komentar
    for st in sql.split(";"):
        st = st.strip()
        if not st or re.match(r"(?i)(DROP|CREATE)\s+DATABASE|USE\s", st):
            continue
        yield st


def run(reset=False):
    conn = get_connection()
    cur = conn.cursor()
    try:
        if reset:
            cur.execute("SET FOREIGN_KEY_CHECKS=0")
            for t in TABLES:
                cur.execute(f"DROP TABLE IF EXISTS {t}")
            cur.execute("SET FOREIGN_KEY_CHECKS=1")
            print("- Tabel lama dihapus")
        for st in statements():
            cur.execute(st)
        conn.commit()
        print("+ Tabel & data awal dibuat. Lanjutkan: python seed.py")
    finally:
        cur.close()
        conn.close()


if __name__ == "__main__":
    run(reset="--reset" in sys.argv)
