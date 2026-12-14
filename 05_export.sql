--DESKRIPSI: Ekspor 4 VIEW bisnis dan ringkasan penjualan wilayah/metode bayar ke format
--           CSV (UTF-8 dengan HEADER) untuk visualisasi di Tableau Public
--PRASYARAT: Jalankan psql dari folder SQL/ (path 'exports/' relatif terhadap direktori kerja psql);
--            folder exports/ harus sudah ada.

SET search_path TO steam_store;

--1. Ekspor VIEW Pendapatan & Transaksi Bulanan
\copy (SELECT * FROM steam_store.v_monthly_revenue) TO 'exports/01_monthly_revenue.csv' WITH CSV HEADER

--2. Ekspor VIEW Peringkat Teratas Penjualan Game
\copy (SELECT * FROM steam_store.v_top_games_sales) TO 'exports/02_top_games_sales.csv' WITH CSV HEADER

--3. Ekspor VIEW Ringkasan Ulasan & Label Sentimen Steam
\copy (SELECT * FROM steam_store.v_game_reviews_summary) TO 'exports/03_game_reviews_summary.csv' WITH CSV HEADER

--4. Ekspor VIEW Aktivitas Peminjaman Family Sharing
\copy (SELECT * FROM steam_store.v_family_sharing_activity) TO 'exports/04_family_sharing_activity.csv' WITH CSV HEADER

--5. Ekspor Ringkasan Penjualan per Wilayah & Metode Pembayaran
\copy (SELECT u.region, p.payment_method, COUNT(p.purchase_id) AS total_orders, SUM(p.total_amount) AS total_revenue, ROUND(AVG(p.total_amount), 2) AS avg_order_value FROM steam_store.users u JOIN steam_store.purchases p ON u.user_id = p.user_id GROUP BY u.region, p.payment_method ORDER BY u.region, total_revenue DESC, p.payment_method) TO 'exports/05_region_payment_sales.csv' WITH CSV HEADER
