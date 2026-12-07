"""App factory: membuat dan mengonfigurasi aplikasi Flask."""
import os

from flask import Flask, jsonify, send_from_directory
from flask_cors import CORS

from .config import Config


def create_app():
    app = Flask(__name__)
    app.config.from_object(Config)
    if Config.PRODUCTION and Config.SECRET_KEY == "dev-secret-key":
        raise RuntimeError("Server produksi butuh DB_PASSWORD atau SECRET_KEY "
                           "(set di Environment Variables)")
    CORS(app)  # izinkan akses dari aplikasi Flutter

    # Registrasi blueprint (modul endpoint)
    from .routes.auth import bp as auth_bp
    from .routes.menu import bp as menu_bp
    from .routes.inventory import bp as inventory_bp
    from .routes.customers import bp as customers_bp
    from .routes.orders import bp as orders_bp
    from .routes.payments import bp as payments_bp
    from .routes.reports import bp as reports_bp
    from .routes.branches import bp as branches_bp

    for bp in (auth_bp, menu_bp, inventory_bp, customers_bp,
               orders_bp, payments_bp, reports_bp, branches_bp):
        app.register_blueprint(bp)

    # Versi web aplikasi Flutter (folder pos-backend/web) disajikan di alamat
    # yang sama dengan API, sehingga cukup satu link untuk web & backend.
    web_dir = os.path.join(os.path.dirname(os.path.dirname(__file__)), "web")

    @app.route("/")
    def index():
        if os.path.isfile(os.path.join(web_dir, "index.html")):
            return send_from_directory(web_dir, "index.html")
        return api_info()

    @app.route("/<path:filename>")
    def web_files(filename):
        # Rute API (/auth, /menu, ...) lebih spesifik sehingga tetap didahulukan.
        return send_from_directory(web_dir, filename)

    @app.route("/api")
    def api_info():
        return jsonify({
            "app": "Sistem Informasi POS Berbasis Cloud + CRM",
            "status": "running",
            "version": "1.5.1 (autentikasi dua faktor pemilik)",
        })

    @app.route("/health")
    def health():
        return jsonify({"status": "ok"})

    return app
