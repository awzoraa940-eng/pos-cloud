"""Helper koneksi basis data MySQL menggunakan mysql-connector-python.

Memakai *connection pool*: koneksi dibuka sekali lalu dipakai ulang. Ini penting
untuk database cloud, karena membuka koneksi baru (TCP + SSL + login) memakan
beberapa kali bolak-balik jaringan dan bisa >1 detik per koneksi.
"""
import os
import time

import mysql.connector
from mysql.connector import errors, pooling

from .config import Config

_BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_IDLE_CHECK_SECONDS = 300   # koneksi menganggur > 5 menit dicek dulu (ping)

_pool = None
_pool_pid = None
_last_used = {}


def _conn_options():
    opts = dict(
        host=Config.DB_HOST,
        port=Config.DB_PORT,
        user=Config.DB_USER,
        password=Config.DB_PASSWORD,
        database=Config.DB_NAME,
        autocommit=True,          # transaksi dibuka eksplisit di get_connection()
        connection_timeout=15,
        time_zone=Config.DB_TIME_ZONE,  # jam & CURDATE() mengikuti WIB
    )
    if Config.DB_SSL_CA:
        ca = Config.DB_SSL_CA
        if not os.path.isabs(ca):
            ca = os.path.join(_BASE_DIR, ca)
        opts.update(ssl_ca=ca, ssl_verify_cert=True)
    elif not Config.DB_SSL:
        opts["ssl_disabled"] = True  # MySQL lokal (Laragon/XAMPP)
    return opts


def _get_pool():
    """Satu pool per proses (gunicorn membuat beberapa proses worker)."""
    global _pool, _pool_pid
    if _pool is None or _pool_pid != os.getpid():
        _pool = pooling.MySQLConnectionPool(
            pool_name=f"pos_{os.getpid()}",
            pool_size=Config.DB_POOL_SIZE,
            pool_reset_session=False,
            **_conn_options(),
        )
        _pool_pid = os.getpid()
    return _pool


def _borrow():
    """Ambil koneksi dari pool; bila pool penuh, buka koneksi biasa."""
    try:
        conn = _get_pool().get_connection()
    except errors.PoolError:
        return mysql.connector.connect(**_conn_options())
    raw = getattr(conn, "_cnx", conn)
    last = _last_used.get(id(raw))
    if last is not None and time.time() - last > _IDLE_CHECK_SECONDS:
        conn.ping(reconnect=True, attempts=2, delay=0)
    return conn


def _release(conn):
    """Kembalikan koneksi ke pool (atau tutup bila bukan dari pool)."""
    _last_used[id(getattr(conn, "_cnx", conn))] = time.time()
    try:
        conn.close()
    except errors.Error:
        pass


class _Connection:
    """Pembungkus koneksi untuk operasi multi-langkah (transaksi).

    Transaksi sudah dimulai saat dibuat. Bila pemanggil keluar tanpa commit,
    close() otomatis rollback agar koneksi kembali ke pool dalam keadaan bersih.
    """

    def __init__(self, conn):
        self._conn = conn
        conn.start_transaction()

    def __getattr__(self, name):
        return getattr(self._conn, name)

    def close(self):
        try:
            if self._conn.in_transaction:
                self._conn.rollback()
        finally:
            _release(self._conn)


def get_connection():
    """Koneksi untuk transaksi atomik (mis. simpan order + item + pembayaran).
    Wajib diakhiri commit()/rollback() lalu close()."""
    return _Connection(_borrow())


def _run(fn, retry=True):
    """Jalankan fn(conn); bila koneksi ternyata terputus, coba sekali lagi
    (hanya untuk SELECT, agar INSERT tidak tercatat dua kali)."""
    for attempt in ((1, 2) if retry else (2,)):
        conn = _borrow()
        try:
            return fn(conn)
        except (errors.OperationalError, errors.InterfaceError):
            if attempt == 2:
                raise
            try:
                conn.reconnect(attempts=2, delay=0)
            except errors.Error:
                pass
        finally:
            _release(conn)


def query(sql, params=None, fetch="all"):
    """Menjalankan query SELECT dan mengembalikan hasil sebagai dict.

    fetch = "all"  -> daftar baris
    fetch = "one"  -> satu baris (atau None)
    """
    def fn(conn):
        cur = conn.cursor(dictionary=True)
        try:
            cur.execute(sql, params or ())
            return cur.fetchone() if fetch == "one" else cur.fetchall()
        finally:
            cur.close()
    return _run(fn)


def execute(sql, params=None):
    """Menjalankan query INSERT/UPDATE/DELETE. Mengembalikan lastrowid."""
    def fn(conn):
        cur = conn.cursor()
        try:
            cur.execute(sql, params or ())
            return cur.lastrowid
        finally:
            cur.close()
    return _run(fn, retry=False)
