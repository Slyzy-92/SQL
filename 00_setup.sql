--DESKRIPSI: Inisialisasi role admin, database, dan skema steam_store.
--PRASYARAT : Jalankan sebagai SUPERUSER (mis. postgres) melalui psql (memakai meta-command \connect).
--            Skrip ini sekaligus menjadi titik reset: database & role admin lama dihapus lalu dibuat ulang.

--1. Bersihkan database dan role lama jika skrip dijalankan ulang dari awal
DROP DATABASE IF EXISTS steam_store_db;
DROP ROLE IF EXISTS steam_store_admin;

--2. Buat role admin sebagai pemilik objek database (bukan superuser)
--CATATAN: Password di bawah hanya untuk lingkungan pengembangan/tugas.
CREATE ROLE steam_store_admin WITH
    LOGIN 
    PASSWORD 'AdminSteam2026!'
    CREATEDB;

--3. Buat database proyek dengan pemilik role steam_store_admin
--CATATAN: Nama locale bergantung pada OS (Linux: en_US.UTF-8; Windows: mis. 'English_United States.1252').
--         Sesuaikan LC_COLLATE/LC_CTYPE jika CREATE DATABASE gagal.
CREATE DATABASE steam_store_db WITH
    OWNER = steam_store_admin
    ENCODING = 'UTF8'
    LC_COLLATE = 'en_US.UTF-8'
    LC_CTYPE = 'en_US.UTF-8'
    TEMPLATE = template0;

--4. Cabut hak akses dari PUBLIC pada database steam_store_db demi keamanan data
REVOKE ALL ON DATABASE steam_store_db FROM PUBLIC;
GRANT CONNECT ON DATABASE steam_store_db to steam_store_admin;

--5. Koneksi ke database baru dan atur skema khusus domain (bukan publik)
\connect steam_store_db

--6. Hapus skema publik bawaan atau cabut hak aksesnya agar objek terisolasi
REVOKE ALL ON SCHEMA public FROM PUBLIC;

--7. Buat skema sesuai nama domain dengan pemilik role steam_store_admin
CREATE SCHEMA IF NOT EXISTS steam_store AUTHORIZATION steam_store_admin;

--8. Atur default search_path role admin agar otomatis mengarah ke skema steam_store
ALTER ROLE steam_store_admin IN DATABASE steam_store_db SET search_path TO steam_store;
