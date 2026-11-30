# Sistem Informasi POS Berbasis Cloud + CRM (Multi-Cabang)

Aplikasi kasir (POS) untuk usaha multi-cabang: satu pemilik memantau banyak
cabang, tiap cabang punya akun kasir, menu, dan stok bahan bakunya sendiri.
Studi kasus: coffee shop.

## Link

| Bagian          | Link |
|-----------------|------|
| 🌐 Aplikasi web | https://surely-mint-pelican.eur-1.aiven.app |
| 📱 APK Android  | [Download POS-Cloud.apk](https://github.com/awzoraa940-eng/pos-cloud/releases/latest/download/POS-Cloud.apk) · [semua versi](https://github.com/awzoraa940-eng/pos-cloud/releases) |
| 💻 Source code  | https://github.com/awzoraa940-eng/pos-cloud (repo ini) |
| 🔌 API backend  | https://surely-mint-pelican.eur-1.aiven.app/api · [daftar endpoint](pos-backend/README.md#5-daftar-endpoint) |
| 🗄️ Database     | Aiven MySQL 8 (Singapura). Struktur tabel: [`schema.sql`](pos-backend/schema.sql) |

**Akun login dan akses database (baca-saja) tidak dicantumkan di sini.**
Silakan minta ke pemilik proyek; akan dikirim lewat jalur pribadi.

> APK: setelah diunduh, izinkan "Instal dari sumber tidak dikenal" di HP Android.

## Arsitektur

```
 Aplikasi Flutter (APK / web) ──HTTPS──> Backend Flask (Aiven Runtime, Frankfurt)
                                              │ SSL
                                              ▼
                                        MySQL (Aiven, Singapura)
```

| Folder          | Isi                                                   |
|-----------------|-------------------------------------------------------|
| `pos-backend/`  | REST API Flask + MySQL (lihat `pos-backend/README.md`) |
| `pos-backend/web/` | Hasil build web Flutter, disajikan backend di `/`  |
| `pos_app_full/` | Aplikasi Flutter (Android & web) untuk kasir & pemilik |
| `Dockerfile`    | Image backend untuk deploy ke cloud (port 8080)       |

## Menjalankan sendiri di laptop

```bash
git clone https://github.com/awzoraa940-eng/pos-cloud.git
cd pos-cloud
```

1. **Backend** dengan MySQL lokal (Laragon/XAMPP):
   ```bash
   cd pos-backend
   pip install -r requirements.txt
   copy .env.example .env      # sesuaikan koneksi MySQL
   python init_db.py           # buat tabel
   python seed.py              # akun demo lokal (lihat pos-backend/README.md)
   python run.py               # http://localhost:5000
   ```
2. **Aplikasi Flutter** yang mengarah ke backend lokal:
   ```bash
   cd pos_app_full
   flutter pub get
   flutter run --dart-define=API_URL=http://10.0.2.2:5000    # emulator Android
   ```
   Tanpa `--dart-define`, aplikasi memakai server cloud.

## Memperbarui versi yang dibagikan

```bash
# web (disajikan backend)
cd pos_app_full && flutter build web && cd ../pos-backend && python update_web.py
# APK
cd ../pos_app_full && flutter build apk --release
```
Lalu commit & push, deploy ulang di Aiven Runtime ("Deploy commit"), dan unggah
APK baru ke GitHub Releases.
