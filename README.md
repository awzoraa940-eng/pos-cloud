# Sistem Informasi POS Berbasis Cloud + CRM (Multi-Cabang)

Aplikasi kasir (POS) untuk usaha multi-cabang: satu pemilik memantau banyak
cabang, tiap cabang punya akun kasir, menu, dan stok bahan bakunya sendiri.
Studi kasus: coffee shop.

## Link

| Bagian          | Link |
|-----------------|------|
| 🌐 Aplikasi web | https://surely-mint-pelican.eur-1.aiven.app |
| 📱 APK Android  | [Download POS-Cloud.apk](https://github.com/awzoraa940-eng/pos-cloud/releases/latest/download/POS-Cloud.apk) (versi terbaru: **v1.5.1**) · [semua versi](https://github.com/awzoraa940-eng/pos-cloud/releases) |
| 💻 Source code  | https://github.com/awzoraa940-eng/pos-cloud (repo ini) |
| 🔌 API backend  | https://surely-mint-pelican.eur-1.aiven.app/api · [daftar endpoint](pos-backend/README.md#5-daftar-endpoint) |
| 🗄️ Database     | Aiven MySQL 8 (Singapura). Struktur tabel: [`schema.sql`](pos-backend/schema.sql) |

**Akun login dan akses database (baca-saja) tidak dicantumkan di sini.**
Silakan minta ke pemilik proyek; akan dikirim lewat jalur pribadi.

> APK: setelah diunduh, izinkan "Instal dari sumber tidak dikenal" di HP Android.
> APK versi baru bisa dipasang langsung menimpa versi lama.

## Riwayat versi

| Versi | Tanggal | Perubahan utama |
|-------|---------|-----------------|
| [v1.5.1](https://github.com/awzoraa940-eng/pos-cloud/releases/tag/v1.5.1) | 7 Des 2026 | Perbaikan hasil uji di server produksi: batas 5 kali kode 2FA salah kini disimpan di basis data sehingga berlaku untuk semua worker server; sesi verifikasi lama otomatis tidak berlaku dan hanya bisa dipakai sekali. APK sama dengan v1.5 (versi aplikasi 1.5.0); cukup perbarui server. Diuji di server produksi: 16/16 pemeriksaan 2FA lulus. |
| [v1.5](https://github.com/awzoraa940-eng/pos-cloud/releases/tag/v1.5) | 7 Des 2026 | **Autentikasi dua faktor (2FA) untuk pemilik**: menu Keamanan Akun (ikon perisai) untuk mengaktifkan kode 6 digit dari Google/Microsoft Authenticator lewat QR code; login pemilik yang mengaktifkannya meminta kode setelah password. Kode hanya berlaku sekali, maksimal 5 kali salah per sesi login. **Laporan laba** (`/reports/profit`) kini memakai COGS sebenarnya dari resep, bukan estimasi 35%. |
| [v1.4](https://github.com/awzoraa940-eng/pos-cloud/releases/tag/v1.4) | 7 Des 2026 | **Cetak struk & invoice PDF**: struk printer kasir 58/80 mm, invoice A4, atau unduh/bagikan PDF (WhatsApp, email). **Daftar sebagai pemilik usaha**: pemilik baru mendaftar sendiri dari layar login; nama usaha otomatis menjadi cabang pertama (opsional diisi menu & stok contoh). |
| [v1.3.1](https://github.com/awzoraa940-eng/pos-cloud/releases/tag/v1.3.1) | 1 Des 2026 | Perbaikan: label "Uang pas" dan nominal cepat di halaman pembayaran kini terlihat; tombol Transaksi Baru / Lihat Struk tidak terpotong di HP. |
| [v1.3](https://github.com/awzoraa940-eng/pos-cloud/releases/tag/v1.3) | 1 Des 2026 | **Tampilan baru**: tema seragam di semua halaman; login dua panel di laptop; dashboard pemilik dengan kartu ringkasan, grafik pendapatan per cabang & produk terlaris; kasir dengan pencarian & filter kategori; halaman pembayaran dan struk lebih rapi. Juga mencakup **CRM pelanggan** (member & poin), **stok otomatis via resep**, **riwayat & pembatalan transaksi**, serta tampilan responsif untuk HP, tablet, dan laptop. |
| [v1.2](https://github.com/awzoraa940-eng/pos-cloud/releases/tag/v1.2) | 30 Nov 2026 | Multi-cabang dan kode cabang (kasir mendaftar sendiri, disetujui pemilik). |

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
