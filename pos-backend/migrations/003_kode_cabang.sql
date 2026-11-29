-- ============================================================
-- Migrasi 003: kode cabang untuk pendaftaran kasir
-- Kasir mendaftar sendiri memakai kode cabang dari pemilik, lalu
-- akunnya menunggu persetujuan pemilik (is_pending = 1).
-- Kode tiap cabang dibuat otomatis oleh aplikasi saat pertama dibutuhkan.
-- ============================================================
ALTER TABLE branches ADD COLUMN join_code VARCHAR(12) NULL AFTER phone;
ALTER TABLE branches ADD UNIQUE KEY uq_branches_join_code (join_code);
ALTER TABLE users ADD COLUMN is_pending TINYINT(1) NOT NULL DEFAULT 0 AFTER is_active;
