"""TOTP (Time-based One-Time Password, RFC 6238) untuk autentikasi dua faktor.

Kode 6 digit berubah setiap 30 detik dan dihitung dari kunci rahasia yang
disimpan server dan aplikasi autentikator di HP pemilik (Google Authenticator,
Microsoft Authenticator, dll):

    T    = floor(waktu_unix / 30)
    HS   = HMAC-SHA1(kunci, T sebagai 8 byte big-endian)
    o    = 4 bit terakhir HS
    kode = (31 bit HS[o..o+3]) mod 10^6
"""
import base64
import hashlib
import hmac
import secrets
import struct
import time
from urllib.parse import quote

STEP = 30          # detik per kode
DIGITS = 6
WINDOW = 1         # toleransi selisih jam HP: 1 langkah sebelum/sesudah
ISSUER = "POS Cloud"


def new_secret():
    """Kunci acak 160 bit dalam Base32 (format standar aplikasi autentikator)."""
    return base64.b32encode(secrets.token_bytes(20)).decode().rstrip("=")


def _key(secret):
    s = secret.strip().replace(" ", "").upper()
    return base64.b32decode(s + "=" * (-len(s) % 8))


def code_at(secret, step, digits=DIGITS):
    hs = hmac.new(_key(secret), struct.pack(">Q", step), hashlib.sha1).digest()
    o = hs[-1] & 0x0F
    num = struct.unpack(">I", hs[o:o + 4])[0] & 0x7FFFFFFF
    return str(num % (10 ** digits)).zfill(digits)


def current_step(now=None):
    return int((time.time() if now is None else now) // STEP)


def verify(secret, code, last_step=None, now=None):
    """Kembalikan langkah waktu (step) bila kode benar, selain itu None.

    last_step: langkah terakhir yang sudah dipakai, agar kode yang sama tidak
    bisa dipakai dua kali (replay).
    """
    code = "".join(ch for ch in str(code or "") if ch.isdigit())
    if not secret or len(code) != DIGITS:
        return None
    now_step = current_step(now)
    for step in range(now_step - WINDOW, now_step + WINDOW + 1):
        if last_step is not None and step <= last_step:
            continue
        if hmac.compare_digest(code_at(secret, step), code):
            return step
    return None


def provisioning_uri(secret, account):
    """Isi QR code yang dipindai aplikasi autentikator."""
    label = quote(f"{ISSUER}:{account}", safe=":@")
    return (f"otpauth://totp/{label}?secret={secret}&issuer={quote(ISSUER)}"
            f"&algorithm=SHA1&digits={DIGITS}&period={STEP}")
