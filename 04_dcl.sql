--DESKRIPSI: Implementasi hak akses berbasis peran (DCL - LEAST PRIVILEGE):
-- steam_store_admin (pemilik database & skema)
-- steam_store_app (LOGIN: SELECT, INSERT, UPDATE: tanpa DELETE & DDL)
-- steam_store_report (NOLOGIN: SELECT pada VIEW saja)
-- dashboard_reader (LOGIN: anggota role steam_store_report)

--PRASYARAT: dijalankan oleh SUPERUSER (mis. postgres) dan terhubung ke database steam_store_db,
--            karena skrip ini membuat/menghapus role (steam_store_admin hanya memiliki CREATEDB).
--            Skrip ini idempotent: aman dijalankan berulang kali.
SELECT (SELECT rolsuper FROM pg_roles WHERE rolname = current_user)
       AND current_database() = 'steam_store_db' AS prasyarat_ok \gset
\if :prasyarat_ok
\else
    \echo 'ERROR: 04_dcl.sql harus dijalankan oleh superuser dan terhubung ke database steam_store_db.'
    \quit
\endif

--1. Cabut hak akses default dari PUBLIC untuk prinsip Least Privilege
REVOKE ALL PRIVILEGES ON DATABASE steam_store_db FROM PUBLIC;
REVOKE ALL PRIVILEGES ON SCHEMA steam_store FROM PUBLIC;
REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA steam_store FROM PUBLIC;

--Bersihkan role lama jika skrip dijalankan ulang.
--DROP OWNED BY mencabut seluruh hak akses role pada database ini; tanpa langkah ini DROP ROLE gagal
--("role cannot be dropped because some objects depend on it"). Urutan: anggota dulu, lalu group role.
DO $$
DECLARE
    r TEXT;
BEGIN
    FOREACH r IN ARRAY ARRAY['dashboard_reader', 'steam_store_report', 'steam_store_app'] LOOP
        IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
            EXECUTE format('DROP OWNED BY %I', r);
            EXECUTE format('DROP ROLE %I', r);
        END IF;
    END LOOP;
END $$;

--2. Pastikan hak penuh pemilik (steam_store_admin) tetap terjaga
GRANT ALL PRIVILEGES ON DATABASE steam_store_db TO steam_store_admin;
GRANT ALL PRIVILEGES ON SCHEMA steam_store TO steam_store_admin;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA steam_store TO steam_store_admin;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA steam_store TO steam_store_admin;

--3. Role aplikasi (steam_store_app) (SELECT, INSERT, UPDATE: tanpa DELETE & DDL)
CREATE ROLE steam_store_app WITH LOGIN PASSWORD 'AppSteam2026!';
GRANT CONNECT ON DATABASE steam_store_db TO steam_store_app;
GRANT USAGE ON SCHEMA steam_store TO steam_store_app;

GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA steam_store TO steam_store_app;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA steam_store TO steam_store_app;
ALTER ROLE steam_store_app IN DATABASE steam_store_db SET search_path to steam_store, public;

--4. Group role pelaporan (steam_store_report) (NOLOGIN, SELECT pada VIEW saja)
CREATE ROLE steam_store_report WITH NOLOGIN;
GRANT CONNECT ON DATABASE steam_store_db TO steam_store_report;
GRANT USAGE ON SCHEMA steam_store TO steam_store_report;

GRANT SELECT ON
    steam_store.v_monthly_revenue,
    steam_store.v_top_games_sales,
    steam_store.v_game_reviews_summary,
    steam_store.v_family_sharing_activity,
    steam_store.v_region_payment_sales,
    steam_store.v_genre_performance
TO steam_store_report;

--5. USER DASHBOARD (dashboard_reader) (LOGIN, anggota role steam_store_report)
CREATE ROLE dashboard_reader WITH LOGIN PASSWORD 'ReaderSteam2026!';
GRANT steam_store_report TO dashboard_reader;
ALTER ROLE dashboard_reader IN DATABASE steam_store_db SET search_path TO steam_store, public;
