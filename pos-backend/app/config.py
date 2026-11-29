"""Konfigurasi aplikasi: membaca variabel lingkungan (file .env saat lokal,
atau Environment Variables di dashboard layanan cloud)."""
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

    SECRET_KEY = os.getenv("SECRET_KEY", "dev-secret-key")
    TAX_RATE = float(os.getenv("TAX_RATE", 0))
    POINT_DIVISOR = int(os.getenv("POINT_DIVISOR", 1000))

    # Mode produksi (di cloud): set FLASK_ENV=production
    PRODUCTION = os.getenv("FLASK_ENV") == "production"
