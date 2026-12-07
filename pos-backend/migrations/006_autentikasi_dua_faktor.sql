-- ============================================================
-- Migrasi 006: autentikasi dua faktor (TOTP) untuk akun pemilik
-- totp_secret    : kunci rahasia aplikasi autentikator (Base32)
-- totp_enabled   : 1 = login wajib memasukkan kode 6 digit
-- totp_last_step : langkah waktu kode terakhir yang dipakai (cegah replay)
-- Hanya menambah kolom; data lama tidak berubah.
-- ============================================================
ALTER TABLE users
    ADD COLUMN totp_secret    VARCHAR(64) NULL,
    ADD COLUMN totp_enabled   TINYINT(1)  NOT NULL DEFAULT 0,
    ADD COLUMN totp_last_step BIGINT      NULL;
