# Backend — Sistem Informasi POS Berbasis Cloud + CRM

Backend REST API untuk Tugas Akhir (CD 4 - Implementasi).
Studi kasus: **Coffee Shop**. Stack: **Flask (Python) + MySQL**.

---

## 1. Persiapan MySQL

**Rekomendasi: Laragon** (gratis, ringan) — http
Langkah:
1. Install Laragon/XAMPP, lalu **Start All** (jalankan Apache + MySQL).
2. Buka **phpMyAdmin** (biasanya http://localhost/phpmyadmin).
3. Buka tab **Import**, pilih file `schema.sql`, klik **Go/Kirim**.
   - Ini otomatis membuat database `pos_cloud` beserta tabel & data awal.

> Default Laragon/XAMPP: user = `root`, password = *(kosong)*.

---

## 2. Persiapan Backend (Python)

Pastikan **Python 3.10+** terpasang. Lalu di folder ini:

```bash
# (opsional) buat virtual environment
python -m venv venv
venv\Scripts\activate          # Windows
# source venv/bin/activate     # Mac/Linux

# install dependensi
pip install -r requirements.txt
```

Salin konfigurasi:

```bash
copy .env.example .env          # Windows
# cp .env.example .env          # Mac/Linux
```

Buka `.env`, sesuaikan bila perlu (umumnya cukup biarkan default untuk Laragon/XAMPP).
Ganti `SECRET_KEY` dengan teks acak Anda sendiri.

---

## 3. Membuat Akun Demo

```bash
python seed.py
```

Akun yang dibuat **di database lokal Anda** (server cloud memakai password
berbeda yang dibagikan terpisah):

| Peran   | Email                | Password    | Cabang             |
|---------|----------------------|-------------|--------------------|
| Pemilik | pemilik@coffee.com   | pemilik123  | (semua cabang)     |
| Kasir   | kasir@coffee.com     | kasir123    | Cabang 1 - Pusat   |
| Kasir   | kasir2@coffee.com    | kasir123    | Cabang 2 - Utara   |
| Kasir   | kasir3@coffee.com    | kasir123    | Cabang 3 - Selatan |
| Kasir   | kasir4@coffee.com    | kasir123    | Cabang 4 - Timur   |
| Kasir   | kasir5@coffee.com    | kasir123    | Cabang 5 - Barat   |

### Fitur Multi-Cabang

Struktur: **Pemilik (1) ──< Cabang (N) ──< Kasir (N)**.

- Setiap akun kasir terhubung ke satu cabang. Transaksi yang dibuat kasir
  otomatis tercatat ke cabangnya.
- Pemilik memantau semua cabangnya: pendapatan per cabang, penjualan per kasir,
  dan daftar transaksi. Pemilik juga bisa membuat, menonaktifkan, mereset
  password, atau memindahkan akun kasir.
- Kasir hanya bisa melihat transaksi cabangnya sendiri.

- **Menu & stok bahan baku milik masing-masing cabang.** Kasir hanya melihat
  dan memesan menu cabangnya. Pemilik mengelola menu & stok tiap cabang; saat
  menambah cabang, menu & stok bisa disalin dari cabang lain (usaha sejenis)
  atau dimulai kosong (usaha berbeda jenis).

- **Kode cabang.** Kasir bisa didaftarkan dua cara:
  1. Pemilik membuat akunnya langsung ("Tambah Kasir"), atau
  2. Kasir mendaftar sendiri di layar login ("Daftar dengan kode cabang")
     memakai kode cabang (mis. `AB7K-M2QX`) yang dibagikan pemilik. Akunnya
     menunggu persetujuan dan baru bisa login setelah pemilik menekan
     **Setujui** di halaman cabang. Pemilik bisa menolak pendaftaran atau
     mengganti kode cabang kapan saja (kode lama langsung tidak berlaku).

- **CRM pelanggan.** Kasir memilih atau mendaftarkan pelanggan saat
  pembayaran; pelanggan mendapat poin loyalitas `L = ⌊T / 1000⌋`. Pelanggan
  berlaku di semua cabang. Ada daftar pelanggan (cari nama/no. HP), detail
  poin, jumlah kunjungan, total belanja, dan riwayat belanja.
- **Stok berkurang otomatis (resep).** Tiap menu punya resep bahan per porsi
  (mis. Matcha Latte = Susu 0.2 liter + Gula 0.015 kg). Saat pembayaran
  berhasil, stok berkurang `B_j = Σ r_ij × q_i` dan biaya bahan (COGS)
  transaksi dicatat. Transaksi ditolak bila stok tidak cukup; kasir melihat
  label "Sisa N porsi" / "Stok habis". Menu tanpa resep tidak mengurangi stok.
- **Pendaftaran pemilik usaha.** Di layar login ada "Daftar sebagai pemilik".
  Pemilik baru mengisi data diri dan nama usaha; usaha itu langsung menjadi
  cabang pertama (opsional diisi menu & stok contoh coffee shop), lalu pemilik
  langsung masuk ke dashboard.
- **Cetak struk / invoice PDF.** Di halaman struk ada tombol "Cetak struk /
  invoice PDF": struk printer kasir 58 mm / 80 mm, invoice A4, atau unduh /
  bagikan invoice PDF (WhatsApp, email). Dialog cetak juga menyediakan
  "Simpan sebagai PDF".
- **Autentikasi dua faktor (pemilik).** Ikon perisai di kanan atas halaman
  pemilik membuka "Keamanan Akun": pindai QR code dengan Google/Microsoft
  Authenticator lalu masukkan kode 6 digit. Setelah aktif, login meminta kode
  setelah password (TOTP RFC 6238, kode sekali pakai, maks. 5 kali salah).
  Uji: `python -m unittest discover tests -v`.
- **Riwayat & pembatalan transaksi.** Kasir melihat riwayat per tanggal,
  struk lengkap (bisa disalin untuk WhatsApp), dan bisa membatalkan transaksi
  hari ini dengan alasan. Pembatalan transaksi lunas mengembalikan stok dan
  menarik kembali poin pelanggan. Pemilik bisa membatalkan kapan saja.

**Sudah punya database lama?** Jangan import ulang `schema.sql` (data akan
terhapus). Jalankan migrasi yang belum pernah dijalankan, berurutan:
```bash
python migrate.py migrations/001_multi_cabang.sql       # bila belum multi-cabang
python migrate.py migrations/002_menu_stok_per_cabang.sql
python migrate.py migrations/003_kode_cabang.sql
python migrate.py migrations/004_crm_resep_riwayat.sql
python migrate.py migrations/005_resep_mie_goreng.sql
python migrate.py migrations/006_autentikasi_dua_faktor.sql   # v1.5: 2FA pemilik
python migrate.py migrations/007_sesi_verifikasi_2fa.sql      # v1.5.1
python seed.py
```
Transaksi lama dipindahkan ke "Cabang 1 - Pusat"; menu & stok lama disalin ke
setiap cabang.

Endpoint baru:

| Method | Endpoint                                   | Keterangan                                   |
|--------|--------------------------------------------|----------------------------------------------|
| GET    | `/branches`                                | Daftar cabang milik pemilik                  |
| POST   | `/branches`                                | Tambah cabang `{name, address, phone}`       |
| PUT    | `/branches/<id>`                           | Ubah cabang                                  |
| DELETE | `/branches/<id>`                           | Hapus cabang (hanya jika belum ada transaksi/kasir) |
| GET    | `/branches/<id>/cashiers`                  | Kasir di cabang + penjualan hari ini         |
| POST   | `/branches/<id>/cashiers`                  | Buat akun kasir `{name, email, password}`    |
| PUT    | `/branches/<id>/cashiers/<user_id>`        | `{name, password, is_active, branch_id}`     |
| POST   | `/branches/<id>/join-code`                 | Ganti kode cabang                            |
| POST   | `/branches/<id>/cashiers/<user_id>/approve`| Setujui kasir yang mendaftar dengan kode     |
| DELETE | `/branches/<id>/cashiers/<user_id>`        | Tolak pendaftaran (hanya yang belum disetujui) |
| POST   | `/auth/join` (publik)                      | Kasir daftar `{name, email, password, join_code}` |
| POST   | `/auth/register-owner` (publik)            | Pemilik usaha daftar `{name, email, password, business_name, address, phone, sample_menu}`; cabang pertama dibuat otomatis, respons berisi token |
| POST   | `/auth/login/verify` (publik)              | Login langkah 2 bila 2FA aktif `{challenge, code}` |
| GET    | `/auth/two-factor`                         | Status 2FA akun pemilik                      |
| POST   | `/auth/two-factor/setup`                   | Buat kunci baru + isi QR code `{secret, otpauth_uri}` |
| POST   | `/auth/two-factor/enable`                  | Aktifkan 2FA `{code}`                        |
| POST   | `/auth/two-factor/disable`                 | Matikan 2FA `{password, code}`               |
| GET    | `/customers?q=`                            | Cari pelanggan + statistik belanja           |
| PUT    | `/customers/<id>`                          | Ubah pelanggan `{name, phone, email}`        |
| GET    | `/customers/<id>/history`                  | Riwayat belanja pelanggan (semua cabang)     |
| GET    | `/menu/<id>/recipe`                        | Resep menu (bahan per porsi)                 |
| PUT    | `/menu/<id>/recipe`                        | Simpan resep `{items:[{inventory_id, quantity}]}` (pemilik) |
| GET    | `/orders/<id>`                             | Struk lengkap: item, pembayaran, pelanggan, info batal |
| POST   | `/orders/<id>/cancel`                      | Batalkan `{reason}`; stok & poin dikembalikan |
| GET    | `/reports/branches?date=`                  | Ringkasan pendapatan semua cabang            |
| GET    | `/reports/daily?branch_id=&date=`          | Laporan harian (gabungan / per cabang)       |
| GET    | `/orders?branch_id=&user_id=&date=`        | Daftar transaksi untuk pemantauan            |

---

## 4. Menjalankan Server

```bash
python run.py
```

Server berjalan di `http://localhost:5000`.
Cek dengan membuka `http://localhost:5000/health` → harus muncul `{"status":"ok"}`.

> Agar bisa diakses dari HP (aplikasi Flutter) di jaringan WiFi yang sama,
> gunakan IP laptop Anda, mis. `http://192.168.1.10:5000`.

---

## 5. Daftar Endpoint

| Modul       | Method | Endpoint                        | Akses    |
|-------------|--------|---------------------------------|----------|
| Auth        | POST   | /auth/register                  | publik   |
| Auth        | POST   | /auth/login                     | publik   |
| Auth        | POST   | /auth/register-owner            | publik   |
| Auth        | POST   | /auth/join                      | publik   |
| Auth        | POST   | /auth/login/verify              | publik   |
| Auth        | GET/POST | /auth/two-factor[/setup\|enable\|disable] | pemilik |
| Menu        | GET    | /menu                           | login    |
| Menu        | GET    | /menu/{id}                      | login    |
| Menu        | POST   | /menu                           | pemilik  |
| Menu        | PUT    | /menu/{id}                      | pemilik  |
| Menu        | DELETE | /menu/{id}                      | pemilik  |
| Inventori   | GET    | /inventory                      | login    |
| Inventori   | PUT    | /inventory/{id}                 | pemilik  |
| Inventori   | GET    | /inventory/alerts               | login    |
| CRM         | GET    | /customers                      | login    |
| CRM         | POST   | /customers                      | login    |
| CRM         | GET    | /customers/{id}                 | login    |
| CRM         | GET    | /customers/{id}/points          | login    |
| CRM         | GET    | /customers/{id}/history         | login    |
| Pesanan     | POST   | /orders                         | login    |
| Pesanan     | GET    | /orders/{id}                    | login    |
| Pesanan     | POST   | /orders/{id}/cancel             | login    |
| Pembayaran  | POST   | /payments                       | login    |
| Pembayaran  | GET    | /payments/{order_id}/receipt    | login    |
| Laporan     | GET    | /reports/daily                  | pemilik  |
| Laporan     | GET    | /reports/profit                 | pemilik  |

Sertakan token pada header endpoint yang butuh login:
`Authorization: Bearer <token-dari-login>`

---

## 6. Contoh Alur Pengujian (pakai Postman / Thunder Client)

**a. Login**
```
POST /auth/login
{ "email": "kasir@coffee.com", "password": "kasir123" }
```
Salin `token` dari respons.

**b. Buat pesanan** (header: Authorization: Bearer <token>)
```
POST /orders
{
  "customer_id": 1,
  "items": [
    { "menu_id": 1, "qty": 1 },
    { "menu_id": 2, "qty": 1 },
    { "menu_id": 3, "qty": 1 },
    { "menu_id": 4, "qty": 1 }
  ]
}
```
Respons: total = 72000 (sesuai contoh CD 4.6).

**c. Bayar**
```
POST /payments
{ "order_id": 1, "method": "cash", "amount_paid": 100000 }
```
Respons: change = 28000, loyalty_points_added = 72.

**d. Cek poin pelanggan**
```
GET /customers/1/points
```

---

## 7. Catatan Kesesuaian dengan Dokumen

- Perhitungan transaksi mengikuti model matematis **CD 4.6** (S, T, K, L, R, COGS, G).
- Perhitungan dilakukan **di sisi server** (CD 4.3) untuk mencegah manipulasi klien.
- Struktur tabel sesuai **CD 4.2** (Class Diagram & ERD Bab 3).
- Endpoint sesuai **Tabel 4.3**.
- Modul CRM (poin loyalitas) sesuai **CD 4.5**.

> Stok bahan baku berkurang otomatis sesuai resep tiap menu (tabel `recipes`),
> dan pemakaian bahan per transaksi dicatat di `order_stock_usage` beserta
> biayanya (kolom `orders.cogs`).
>
> Jam transaksi memakai WIB (`DB_TIME_ZONE`, default `+07:00`), walaupun
> server database cloud berjalan dengan UTC.

---

## Deploy ke Cloud

Backend sudah siap dijalankan di layanan cloud (Railway, Render, VPS, dll).

1. Upload folder `pos-backend` (atau hubungkan repo GitHub). File `Procfile`
   menjalankan server produksi: `gunicorn run:app`.
2. Buat database MySQL di layanan cloud, lalu isi **Environment Variables**:
   - `DATABASE_URL` = `mysql://user:password@host:port/nama_db` (dari penyedia DB)
   - `SECRET_KEY`   = teks acak panjang (wajib; server menolak start bila masih default)
   - `FLASK_ENV`    = `production`
3. Buat tabel & akun awal (sekali saja, dari laptop dengan `DATABASE_URL` cloud
   di `.env`, atau dari console layanan cloud):
   ```bash
   python init_db.py
   python seed.py
   ```
4. Build APK yang mengarah ke server cloud (di folder `pos_app_full`):
   ```bash
   flutter build apk --release --dart-define=API_URL=https://domain-backend-anda
   ```
