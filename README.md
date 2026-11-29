# Sistem Informasi POS Berbasis Cloud + CRM (Multi-Cabang)

| Folder          | Isi                                                   |
|-----------------|-------------------------------------------------------|
| `pos-backend/`  | REST API Flask + MySQL (lihat `pos-backend/README.md`) |
| `pos_app_full/` | Aplikasi Flutter (Android) untuk kasir & pemilik      |
| `Dockerfile`    | Image backend untuk deploy ke cloud (port 8080)       |

## Setup di laptop baru

```bash
git clone https://github.com/loaezasept/pos-cloud.git
cd pos-cloud
```

1. **Backend** (hanya bila ingin menjalankan/mengubah backend di laptop):
   salin file `.env` milik Anda ke `pos-backend/.env` (file ini rahasia, tidak ada
   di GitHub), lalu:
   ```bash
   cd pos-backend
   pip install -r requirements.txt
   python run.py
   ```
2. **Aplikasi Flutter**:
   ```bash
   cd pos_app_full
   flutter pub get
   flutter build apk --release --dart-define=API_URL=https://<url-backend-cloud>
   ```

Database ada di cloud (Aiven MySQL), jadi tidak perlu install MySQL/Laragon
dan tidak perlu memindahkan data.
