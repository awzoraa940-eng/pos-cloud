"""Mengisi data awal: 1 pemilik, 5 cabang, 1 akun kasir per cabang, serta
menu & stok bawaan untuk tiap cabang.

Jalankan setelah schema.sql (instalasi baru) atau migrations/001_multi_cabang.sql
(database lama) diimpor:
    python seed.py
Aman dijalankan berulang kali (data yang sudah ada dilewati).
"""
from werkzeug.security import generate_password_hash
from app.db import execute, query
from app.catalog import add_default_catalog

OWNER = {"name": "Pemilik Demo", "email": "pemilik@coffee.com", "password": "pemilik123"}

# (nama cabang, alamat, [kasir...])
BRANCHES = [
    ("Cabang 1 - Pusat",   "Jl. Merdeka No. 1",   [("Kasir Demo", "kasir@coffee.com")]),
    ("Cabang 2 - Utara",   "Jl. Utara No. 2",     [("Kasir Cabang 2", "kasir2@coffee.com")]),
    ("Cabang 3 - Selatan", "Jl. Selatan No. 3",   [("Kasir Cabang 3", "kasir3@coffee.com")]),
    ("Cabang 4 - Timur",   "Jl. Timur No. 4",     [("Kasir Cabang 4", "kasir4@coffee.com")]),
    ("Cabang 5 - Barat",   "Jl. Barat No. 5",     [("Kasir Cabang 5", "kasir5@coffee.com")]),
]
KASIR_PASSWORD = "kasir123"


def get_or_create_user(name, email, password, role, branch_id=None):
    u = query("SELECT id, branch_id FROM users WHERE email=%s", (email,), fetch="one")
    if u:
        # kasir lama yang belum punya cabang -> hubungkan ke cabangnya
        if role == "kasir" and not u["branch_id"] and branch_id:
            execute("UPDATE users SET branch_id=%s WHERE id=%s", (branch_id, u["id"]))
            print(f"~ {email} dihubungkan ke cabang id {branch_id}")
        else:
            print(f"- {email} sudah ada, dilewati")
        return u["id"]
    uid = execute(
        "INSERT INTO users (name, email, password, role, branch_id) VALUES (%s,%s,%s,%s,%s)",
        (name, email, generate_password_hash(password), role, branch_id),
    )
    print(f"+ Akun {role} dibuat: {email} (password: {password})")
    return uid


def get_or_create_branch(owner_id, name, address, index):
    b = query("SELECT id FROM branches WHERE owner_id=%s AND name=%s",
              (owner_id, name), fetch="one")
    if b:
        return b["id"]
    # Cabang pertama: pakai "Cabang Utama" hasil migrasi bila ada (ganti nama saja)
    if index == 0:
        utama = query("SELECT id FROM branches WHERE owner_id=%s AND name='Cabang Utama'",
                      (owner_id,), fetch="one")
        if utama:
            execute("UPDATE branches SET name=%s, address=%s WHERE id=%s",
                    (name, address, utama["id"]))
            print(f"~ 'Cabang Utama' diganti nama menjadi '{name}'")
            return utama["id"]
    bid = execute("INSERT INTO branches (owner_id, name, address) VALUES (%s,%s,%s)",
                  (owner_id, name, address))
    print(f"+ Cabang dibuat: {name}")
    return bid


def run():
    owner_id = get_or_create_user(OWNER["name"], OWNER["email"], OWNER["password"], "pemilik")
    for i, (bname, addr, cashiers) in enumerate(BRANCHES):
        bid = get_or_create_branch(owner_id, bname, addr, i)
        if not query("SELECT id FROM menu WHERE branch_id=%s LIMIT 1", (bid,), fetch="one"):
            add_default_catalog(bid)
            print(f"  + Menu & stok bawaan ditambahkan ke {bname}")
        for kname, kemail in cashiers:
            get_or_create_user(kname, kemail, KASIR_PASSWORD, "kasir", bid)
    print("Selesai.")


if __name__ == "__main__":
    run()
