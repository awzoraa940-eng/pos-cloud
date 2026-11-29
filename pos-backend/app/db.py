"""Helper koneksi basis data MySQL menggunakan mysql-connector-python."""
import os

import mysql.connector
from .config import Config


_BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def get_connection():
    """Membuka koneksi baru ke MySQL (lokal atau cloud)."""
    opts = dict(
        host=Config.DB_HOST,
        port=Config.DB_PORT,
        user=Config.DB_USER,
        password=Config.DB_PASSWORD,
        database=Config.DB_NAME,
        autocommit=False,
        connection_timeout=15,
    )
    if Config.DB_SSL_CA:
        ca = Config.DB_SSL_CA
        if not os.path.isabs(ca):
            ca = os.path.join(_BASE_DIR, ca)
        opts.update(ssl_ca=ca, ssl_verify_cert=True)
    elif not Config.DB_SSL:
        opts["ssl_disabled"] = True  # MySQL lokal (Laragon/XAMPP)
    return mysql.connector.connect(**opts)


def query(sql, params=None, fetch="all"):
    """Menjalankan query SELECT dan mengembalikan hasil sebagai dict.

    fetch = "all"  -> daftar baris
    fetch = "one"  -> satu baris (atau None)
    """
    conn = get_connection()
    cur = conn.cursor(dictionary=True)
    try:
        cur.execute(sql, params or ())
        if fetch == "one":
            return cur.fetchone()
        return cur.fetchall()
    finally:
        cur.close()
        conn.close()


def execute(sql, params=None):
    """Menjalankan query INSERT/UPDATE/DELETE. Mengembalikan lastrowid."""
    conn = get_connection()
    cur = conn.cursor()
    try:
        cur.execute(sql, params or ())
        conn.commit()
        return cur.lastrowid
    except Exception:
        conn.rollback()
        raise
    finally:
        cur.close()
        conn.close()
