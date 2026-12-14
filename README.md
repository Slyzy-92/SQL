# Sistem Basis Data & Analitik Penjualan Steam Store

Repositori ini berisi rancangan skema relasional (3NF), data simulasi, kueri analitik, implementasi keamanan berbasis peran (Role-Based Access Control / DCL), serta ekspor data untuk visualisasi Business Intelligence pada domain Platform Distribusi Gim Digital (Steam Store)

---

## 1. Anggota Kelompok

1. Zia Ulhaq (D121251024)
2. Andi Muhammad Emir Ali Mourinho (D121251015)
3. Muh. Khairun Afridzaki Takdir (D121251021)
4. Andi Raditya Al Fattah (D121251087)


---

## 2. Deskripsi Domain & Arsitektur Basis Data

Domain yang dimodelkan adalah **Steam Store**, sebuah platform distribusi gim digital yang mengelola katalog gim, transaksi pembelian, kepemilikan pustaka pengguna (*user library*), fitur peminjaman antar-pengguna (*Family Sharing*), serta sistem ulasan pemain.

### Spesifikasi Skema (`steam_store_db` — Skema `steam_store`)
* **10 Tabel Relasional (3NF):**
  1. `users` — Profil pemain, wilayah (*region*), dan saldo *Steam Wallet*.
  2. `developers` — Informasi studio pengembang gim beserta negara asal dan tahun berdiri.
  3. `games` — Katalog judul gim, harga dasar (`base_price`), tanggal rilis, dan referensi pengembang.
  4. `genres` — Daftar kategori genre gim.
  5. `game_genres` — Tabel penghubung relasi *Many-to-Many* (`M:N`) antara gim dan genre.
  6. `purchases` — Header transaksi pembelian, metode pembayaran, diskon, dan total nominal.
  7. `purchase_items` — Detail item gim pada setiap transaksi pembelian.
  8. `user_library` — Daftar gim yang dimiliki setiap akun beserta total jam bermain (`playtime_hours`).
  9. `game_loans` — Catatan aktivitas peminjaman gim (*Family Sharing*) beserta status (`ACTIVE`, `RETURNED`, `REVOKED`).
  10. `reviews` — Ulasan dan rekomendasi pemain yang tervalidasi melalui kepemilikan gim di `user_library`.
* **Integritas Data:** 13 `CHECK` constraints, 6 `UNIQUE` constraints, `FOREIGN KEY` dengan kebijakan `ON DELETE RESTRICT / CASCADE / SET NULL`, serta 6 operasi `ALTER TABLE`.
* **Optimasi Kueri:** 4 `INDEX` pada kolom pencarian dan agregasi utama (`purchase_date`, `game_id`, `title`, `user_id`).
* **6 Analytical `VIEW`:**
  1. `v_monthly_revenue` — Tren pendapatan kotor, jumlah transaksi, rata-rata nilai belanja, dan rata-rata diskon bulanan.
  2. `v_top_games_sales` — Peringkat penjualan dan pendapatan per judul gim beserta pengembangnya.
  3. `v_game_reviews_summary` — Rekapitulasi persentase rekomendasi, label ulasan ala Steam, dan rata-rata jam bermain saat mengulas.
  4. `v_family_sharing_activity` — Statistik peminjaman aktif, dikembalikan, dicabut, dan rata-rata durasi peminjaman per gim.
  5. `v_region_payment_sales` — Distribusi pendapatan dan transaksi berdasarkan wilayah pengguna dan metode pembayaran.
  6. `v_genre_performance` — Kinerja penjualan dan jumlah judul gim per kategori genre.

---

## 3. Struktur Direktori Repositori

```text
kelompok-XX-steam-store/
├── README.md          # Dokumentasi proyek, anggota, cara menjalankan, alat, dan tautan dashboard
├── erd.png            # Diagram Entity-Relationship (ERD) 10 tabel 3NF
├── 00_setup.sql       # Pembuatan role admin (steam_store_admin) & database (steam_store_db)
├── 01_ddl.sql         # Pembuatan tabel, constraint, ALTER TABLE, index, dan 6 VIEW
├── 02_dml.sql         # Pengisian data simulasi (>= 200 transaksi) & 3 operasi UPDATE bermakna
├── 03_query.sql       # Kueri analitik bisnis (JOIN, CTE, Window Function, Subquery, VIEW)
├── 04_dcl.sql         # Konfigurasi keamanan RBAC (steam_store_app, steam_store_report, dashboard_reader)
├── 05_export.sql      # Ekspor 6 VIEW ke file CSV oleh role dashboard_reader
├── 06_uji.sql         # Pengujian integritas constraint, transaksi ACID, dan bukti DCL
├── dashboard/         # File hasil ekspor CSV dan tangkapan layar dashboard
└── laporan.pdf        # Laporan akhir proyek (maksimal 8 halaman)
```

---

## 4. Cara Menjalankan Skrip Secara Berurutan

Seluruh skrip `00` hingga `05` dirancang untuk berjalan berurutan dari basis data kosong tanpa error menggunakan flag **`-v ON_ERROR_STOP=1`**.

### Opsi A: Menggunakan Terminal / PowerShell (`psql`)

```bash
# 1. Setup role admin dan database (dijalankan sebagai superuser postgres)
psql -U postgres -v ON_ERROR_STOP=1 -f 00_setup.sql

# 2. Pembuatan struktur tabel, index, dan VIEW (dijalankan sebagai steam_store_admin)
psql -U steam_store_admin -d steam_store_db -v ON_ERROR_STOP=1 -f 01_ddl.sql

# 3. Pengisian data simulasi dan operasi UPDATE (dijalankan sebagai steam_store_admin)
psql -U steam_store_admin -d steam_store_db -v ON_ERROR_STOP=1 -f 02_dml.sql

# 4. Eksekusi kueri analitik (dijalankan sebagai steam_store_admin)
psql -U steam_store_admin -d steam_store_db -v ON_ERROR_STOP=1 -f 03_query.sql

# 5. Penerapan hak akses DCL / Least Privilege (dijalankan sebagai superuser postgres)
psql -U postgres -d steam_store_db -v ON_ERROR_STOP=1 -f 04_dcl.sql

# 6. Ekspor data VIEW ke format CSV (dijalankan sebagai dashboard_reader)
psql -U dashboard_reader -d steam_store_db -v ON_ERROR_STOP=1 -f 05_export.sql

# 7. Pengujian constraint, transaksi ACID, dan bukti keamanan DCL (dijalankan sebagai postgres)
psql -U postgres -d steam_store_db -f 06_uji.sql
```

> **Catatan Kredensial Role Lokal:**
> * `steam_store_admin`: `AdminSteam2026!`
> * `steam_store_app`: `AppSteam2026!`
> * `dashboard_reader`: `ReaderSteam2026!`

### Opsi B: Menggunakan SQL Shell (`psql` Interaktif)

```sql
\set ON_ERROR_STOP on
\i 00_setup.sql

\c steam_store_db steam_store_admin
\i 01_ddl.sql
\i 02_dml.sql
\i 03_query.sql

\c steam_store_db postgres
\i 04_dcl.sql

\c steam_store_db dashboard_reader
\i 05_export.sql

\c steam_store_db postgres
\i 06_uji.sql
```

---

## 5. Alat & Teknologi yang Digunakan

* **DBMS:** PostgreSQL 19 (SQL Shell)
* **Code Editor & Version Control:** Visual Studio Code, Git, & GitHub
* **Desain ERD:** draw.io (`erd.png`)
* **Visualisasi & BI Dashboard:** Tableau Public (menggunakan sumber data CSV hasil ekspor dari `VIEW` melalui `05_export.sql`)

---

## 6. Tautan Dashboard Interaktif

* **Dashboard Tableau Public:** https://public.tableau.com/app/profile/emir.ali5388/viz/Steam_Store_Analytics/SteamStoreAnalytics?publish=yes
* **Repositori GitHub:** https://github.com/Slyzy-92/SQL