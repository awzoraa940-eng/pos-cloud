"""Menyalin hasil build web Flutter ke folder pos-backend/web agar web aplikasi
ikut disajikan oleh backend (satu link untuk web & API).

Pemakaian (dari folder pos-backend):
    cd ../pos_app_full && flutter build web && cd ../pos-backend
    python update_web.py

Folder canvaskit tidak disalin karena Flutter memuatnya dari CDN Google
(www.gstatic.com), sehingga ukuran web hanya ~4 MB.
"""
import os
import shutil

SRC = os.path.join(os.path.dirname(__file__), "..", "pos_app_full", "build", "web")
DST = os.path.join(os.path.dirname(__file__), "web")

if not os.path.isfile(os.path.join(SRC, "index.html")):
    raise SystemExit("Build web belum ada. Jalankan 'flutter build web' di pos_app_full.")

shutil.rmtree(DST, ignore_errors=True)
shutil.copytree(SRC, DST, ignore=shutil.ignore_patterns("canvaskit", ".last_build_id"))
size = sum(os.path.getsize(os.path.join(d, f)) for d, _, fs in os.walk(DST) for f in fs)
print(f"+ Web disalin ke {os.path.normpath(DST)} ({size / 1e6:.1f} MB)")
