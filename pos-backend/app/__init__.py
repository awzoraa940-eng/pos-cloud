"""App factory: membuat dan mengonfigurasi aplikasi Flask."""
from flask import Flask, jsonify
from flask_cors import CORS

from .config import Config


def create_app():
    app = Flask(__name__)
    app.config.from_object(Config)
    if Config.PRODUCTION and Config.SECRET_KEY in ("dev-secret-key",
                                                   "ganti-dengan-kunci-rahasia-anda"):
        raise RuntimeError("SECRET_KEY wajib diganti di server produksi "
                           "(set Environment Variable SECRET_KEY)")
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

    @app.route("/")
    def index():
        return jsonify({
            "app": "Sistem Informasi POS Berbasis Cloud + CRM",
            "status": "running",
            "version": "1.1 (multi-cabang)",
        })

    @app.route("/health")
    def health():
        return jsonify({"status": "ok"})

    return app
