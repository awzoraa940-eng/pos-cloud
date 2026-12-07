"""Pengujian autentikasi dua faktor (TOTP) tanpa basis data asli.

    cd pos-backend
    python -m unittest discover tests -v
"""
import base64
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
os.environ.setdefault("SECRET_KEY", "kunci-uji-" + "x" * 32)

from werkzeug.security import generate_password_hash  # noqa: E402

from app import create_app, totp  # noqa: E402
import app.auth_utils as auth_utils  # noqa: E402
import app.routes.auth as auth  # noqa: E402


class TestTotp(unittest.TestCase):
    def test_vektor_uji_rfc6238(self):
        """RFC 6238 Lampiran B: SHA1, kunci "12345678901234567890", 8 digit."""
        secret = base64.b32encode(b"12345678901234567890").decode()
        for t, expected in [(59, "94287082"), (1111111109, "07081804"),
                            (1111111111, "14050471"), (1234567890, "89005924"),
                            (2000000000, "69279037"), (20000000000, "65353130")]:
            self.assertEqual(totp.code_at(secret, t // 30, 8), expected)

    def test_toleransi_waktu_dan_replay(self):
        s = totp.new_secret()
        now = 1_800_000_000
        step = totp.current_step(now)
        self.assertEqual(totp.verify(s, totp.code_at(s, step - 1), now=now), step - 1)
        self.assertIsNone(totp.verify(s, totp.code_at(s, step - 2), now=now))
        # kode yang sudah dipakai tidak bisa dipakai lagi
        self.assertIsNone(totp.verify(s, totp.code_at(s, step), last_step=step, now=now))
        self.assertIsNone(totp.verify(s, "12345", now=now))

    def test_uri_qr(self):
        uri = totp.provisioning_uri("ABCDEFGH", "pemilik@coffee.com")
        self.assertTrue(uri.startswith("otpauth://totp/POS%20Cloud:pemilik@coffee.com?"))
        self.assertIn("secret=ABCDEFGH", uri)


class TestAlurDuaFaktor(unittest.TestCase):
    def setUp(self):
        self.u = {"id": 7, "name": "Pemilik", "email": "p@x.com",
                  "password": generate_password_hash("rahasia1"), "role": "pemilik",
                  "is_active": 1, "is_pending": 0, "branch_id": None,
                  "totp_secret": None, "totp_enabled": 0, "totp_last_step": None,
                  "totp_challenge": None, "totp_failed": 0}
        u = self.u

        def query(sql, params=None, fetch="all"):
            return dict(u) if "FROM users" in sql else None

        def execute(sql, params=None):
            if "totp_secret=%s, totp_last_step=NULL" in sql:
                u.update(totp_secret=params[0], totp_last_step=None)
            elif "SET totp_last_step=%s" in sql:
                u["totp_last_step"] = params[0]
            elif "SET totp_enabled=1" in sql:
                u["totp_enabled"] = 1
            elif "SET totp_challenge=%s, totp_failed=0" in sql:
                u.update(totp_challenge=params[0], totp_failed=0)
            elif "SET totp_failed=totp_failed+1" in sql:
                u["totp_failed"] += 1
            elif "SET totp_challenge=NULL, totp_failed=0" in sql:
                u.update(totp_challenge=None, totp_failed=0)
            elif "SET totp_enabled=0" in sql:
                u.update(totp_enabled=0, totp_secret=None, totp_last_step=None)

        self._orig = (auth.query, auth.execute, auth_utils.query)
        auth.query, auth.execute, auth_utils.query = query, execute, query
        self.c = create_app().test_client()

    def tearDown(self):
        auth.query, auth.execute, auth_utils.query = self._orig

    def post(self, path, body, tok=None):
        r = self.c.post(path, json=body,
                        headers={"Authorization": "Bearer " + tok} if tok else {})
        return r.status_code, r.get_json()

    def login(self):
        return self.post("/auth/login", {"email": "p@x.com", "password": "rahasia1"})

    def aktifkan(self):
        tok = self.login()[1]["token"]
        secret = self.post("/auth/two-factor/setup", {}, tok)[1]["secret"]
        code = totp.code_at(secret, totp.current_step())
        st, _ = self.post("/auth/two-factor/enable", {"code": code}, tok)
        self.assertEqual(st, 200)
        return tok, secret

    def test_aktifkan_butuh_kode_benar(self):
        tok = self.login()[1]["token"]
        self.post("/auth/two-factor/setup", {}, tok)
        st, _ = self.post("/auth/two-factor/enable", {"code": "000000"}, tok)
        self.assertEqual(st, 400)
        self.assertEqual(self.u["totp_enabled"], 0)

    def test_login_dua_langkah(self):
        _, secret = self.aktifkan()
        st, r = self.login()
        self.assertEqual(st, 200)
        self.assertTrue(r["two_factor_required"])
        self.assertNotIn("token", r)
        # token tantangan tidak bisa dipakai sebagai token login
        h = {"Authorization": "Bearer " + r["challenge"]}
        self.assertEqual(self.c.get("/auth/two-factor", headers=h).status_code, 401)
        code = totp.code_at(secret, totp.current_step() + 1)
        st, r2 = self.post("/auth/login/verify", {"challenge": r["challenge"], "code": code})
        self.assertEqual(st, 200)
        self.assertEqual(r2["user"]["role"], "pemilik")
        self.assertTrue(r2["user"]["totp_enabled"])

    def test_kode_tidak_bisa_dipakai_ulang(self):
        _, secret = self.aktifkan()   # kode langkah sekarang sudah terpakai
        ch = self.login()[1]["challenge"]
        code = totp.code_at(secret, totp.current_step())
        st, _ = self.post("/auth/login/verify", {"challenge": ch, "code": code})
        self.assertEqual(st, 401)

    def test_batas_percobaan_kode_salah(self):
        self.aktifkan()
        ch = self.login()[1]["challenge"]
        codes = [self.post("/auth/login/verify", {"challenge": ch, "code": "111111"})[0]
                 for _ in range(6)]
        self.assertEqual(codes[:5], [401] * 5)
        self.assertEqual(codes[5], 429)

    def test_sesi_lama_tidak_berlaku_setelah_login_ulang(self):
        """Batas percobaan tidak bisa diakali dengan membuka banyak sesi login."""
        _, secret = self.aktifkan()
        ch_lama = self.login()[1]["challenge"]
        self.login()                                  # sesi baru menggantikan sesi lama
        code = totp.code_at(secret, totp.current_step() + 1)
        st, _ = self.post("/auth/login/verify", {"challenge": ch_lama, "code": code})
        self.assertEqual(st, 401)

    def test_sesi_hanya_sekali_pakai(self):
        _, secret = self.aktifkan()
        ch = self.login()[1]["challenge"]
        code = totp.code_at(secret, totp.current_step() + 1)
        self.assertEqual(self.post("/auth/login/verify", {"challenge": ch, "code": code})[0], 200)
        self.u["totp_last_step"] = None
        self.assertEqual(self.post("/auth/login/verify", {"challenge": ch, "code": code})[0], 401)

    def test_matikan_butuh_password_dan_kode(self):
        tok, secret = self.aktifkan()
        st, _ = self.post("/auth/two-factor/disable", {"password": "salah", "code": "1"}, tok)
        self.assertEqual(st, 400)
        self.u["totp_last_step"] = None
        code = totp.code_at(secret, totp.current_step())
        st, _ = self.post("/auth/two-factor/disable", {"password": "rahasia1", "code": code}, tok)
        self.assertEqual(st, 200)
        self.assertIn("token", self.login()[1])   # login kembali tanpa kode


if __name__ == "__main__":
    unittest.main()
