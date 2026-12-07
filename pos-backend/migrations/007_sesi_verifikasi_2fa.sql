-- ============================================================
-- Migrasi 007: sesi verifikasi 2FA disimpan di basis data
-- Server berjalan dengan beberapa worker gunicorn, sehingga penghitung
-- percobaan kode salah tidak boleh disimpan di memori proses.
-- totp_challenge : id sesi verifikasi aktif (token tantangan terakhir)
-- totp_failed    : jumlah kode salah pada sesi tersebut (maks. 5)
-- Hanya menambah kolom; data lama tidak berubah.
-- ============================================================
ALTER TABLE users
    ADD COLUMN totp_challenge VARCHAR(32) NULL,
    ADD COLUMN totp_failed    INT         NOT NULL DEFAULT 0;
