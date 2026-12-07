"""Pengujian laporan laba: COGS diambil dari resep (orders.cogs), bukan estimasi."""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
os.environ.setdefault("SECRET_KEY", "kunci-uji-" + "x" * 32)

from app import create_app  # noqa: E402
import app.auth_utils as auth_utils  # noqa: E402
import app.routes.reports as reports  # noqa: E402


class TestLaporanLaba(unittest.TestCase):
    def setUp(self):
        self.sql = []

        def query(sql, params=None, fetch="all"):
            self.sql.append(sql)
            if "FROM users" in sql:
                return {"id": 1, "role": "pemilik", "is_active": 1, "branch_id": None}
            if "FROM branches" in sql:
                return [{"id": 3}]
            return {"revenue": 128000, "cogs": 41250.5, "orders": 2}

        self._orig = (reports.query, auth_utils.query)
        reports.query = auth_utils.query = query
        app = create_app()
        self.c = app.test_client()
        with app.app_context():
            self.tok = auth_utils.create_token(
                {"id": 1, "role": "pemilik", "branch_id": None, "name": "P",
                 "email": "p@x.com"})

    def tearDown(self):
        reports.query, auth_utils.query = self._orig

    def test_cogs_dari_resep(self):
        r = self.c.get("/reports/profit",
                       headers={"Authorization": "Bearer " + self.tok})
        self.assertEqual(r.status_code, 200)
        d = r.get_json()
        self.assertEqual(d["cogs"], 41250.5)          # bukan 35% x 128.000
        self.assertEqual(d["gross_profit"], 86749.5)
        self.assertEqual(d["gross_margin_percent"], 67.8)
        self.assertEqual(d["cogs_source"], "resep")
        self.assertTrue(any("SUM(o.cogs)" in s for s in self.sql))


if __name__ == "__main__":
    unittest.main()
