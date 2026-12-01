"""Konfigurasi aplikasi: membaca variabel lingkungan (file .env saat lokal,
atau Environment Variables di dashboard layanan cloud)."""
import hashlib
import os
from urllib.parse import urlparse, unquote, parse_qs

from dotenv import load_dotenv

load_dotenv()


def _db_from_url():
    """Layanan cloud (Railway, Render, Aiven, dll) biasanya memberi satu URL:
    mysql://user:password@host:port/nama_db  -> diurai menjadi komponen."""
    url = os.getenv("DATABASE_URL") or os.getenv("MYSQL_URL")
    if not url:
        return {}
    u = urlparse(url)
    return {
        "host": u.hostname,
        "port": u.port or 3306,
        "user": unquote(u.username or ""),
        "password": unquote(u.password or ""),
        "name": u.path.lstrip("/") or None,
        # mis. ?ssl-mode=REQUIRED (format Aiven)
        "ssl": parse_qs(u.query).get("ssl-mode", [""])[0].upper()
               in ("REQUIRED", "VERIFY_CA", "VERIFY_IDENTITY"),
    }


_url = _db_from_url()

_PLACEHOLDER_KEYS = {"", "dev-secret-key", "ganti-dengan-kunci-rahasia-anda",
                     "GANTI_DENGAN_SECRET_KEY"}


def _secret_key(db_password):
    key = os.getenv("SECRET_KEY", "").strip()
    if key not in _PLACEHOLDER_KEYS:
        return key
    if db_password:
        return hashlib.sha256(f"pos-cloud-jwt:{db_password}".encode()).hexdigest()
    return "dev-secret-key"  # hanya untuk MySQL lokal tanpa password


class Config:
    DB_HOST = _url.get("host") or os.getenv("DB_HOST", "localhost")
    DB_PORT = int(_url.get("port") or os.getenv("DB_PORT", 3306))
    DB_USER = _url.get("user") or os.getenv("DB_USER", "root")
    DB_PASSWORD = _url.get("password") if _url else os.getenv("DB_PASSWORD", "")
    DB_NAME = _url.get("name") or os.getenv("DB_NAME", "pos_cloud")

    # Koneksi terenkripsi (wajib untuk database cloud seperti Aiven).
    # DB_SSL_CA = path file sertifikat CA (mis. ca.pem) -> sertifikat server diverifikasi.
    DB_SSL = _url.get("ssl") or os.getenv("DB_SSL", "").lower() in ("1", "true", "yes")
    DB_SSL_CA = os.getenv("DB_SSL_CA") or None
    # Jumlah koneksi yang disimpan & dipakai ulang per proses
    DB_POOL_SIZE = int(os.getenv("DB_POOL_SIZE", 3))
    # Zona waktu sesi database. Server cloud memakai UTC; agar jam transaksi
    # dan "hari ini" (CURDATE) sesuai jam toko, sesi diset ke WIB (+07:00).
    DB_TIME_ZONE = os.getenv("DB_TIME_ZONE", "+07:00")

    # Kunci tanda tangan token login (JWT). Bila tidak diisi / masih teks contoh,
    # diturunkan otomatis dari password database (tetap rahasia & stabil antar
    # restart), sehingga di server cloud cukup mengisi DB_PASSWORD saja.
    SECRET_KEY = _secret_key(DB_PASSWORD)
    TAX_RATE = float(os.getenv("TAX_RATE", 0))
    POINT_DIVISOR = int(os.getenv("POINT_DIVISOR", 1000))

    # Mode produksi (di cloud): set FLASK_ENV=production
    PRODUCTION = os.getenv("FLASK_ENV") == "production"
