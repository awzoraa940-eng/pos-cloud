"""Menjalankan satu file migrasi SQL ke database yang dikonfigurasi (.env),
termasuk database cloud. Contoh:

    python migrate.py migrations/002_menu_stok_per_cabang.sql
"""
import re
import sys

from app.db import get_connection


def run(path):
    sql = re.sub(r"--[^\n]*", "", open(path, encoding="utf-8").read())
    conn = get_connection()
    cur = conn.cursor()
    try:
        for st in (s.strip() for s in sql.split(";")):
            if not st or re.match(r"(?i)USE\s", st):
                continue
            cur.execute(st)
        conn.commit()
        print(f"+ Migrasi selesai: {path}")
    finally:
        cur.close()
        conn.close()


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("Pemakaian: python migrate.py <file.sql>")
    run(sys.argv[1])
