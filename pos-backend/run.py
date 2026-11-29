"""Titik masuk aplikasi.

Lokal  : python run.py
Cloud  : gunicorn run:app   (lihat Procfile)
"""
import os

from app import create_app

app = create_app()

if __name__ == "__main__":
    # host 0.0.0.0 agar bisa diakses dari perangkat lain (mis. HP) di jaringan sama
    port = int(os.getenv("PORT", 5000))
    app.run(host="0.0.0.0", port=port, debug=not app.config["PRODUCTION"])
