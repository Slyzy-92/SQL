--DESKRIPSI: 10 query analitik bisnis domain Steam Store

SET search_path TO steam_store;

--QUERY 1 (Agregasi per periode): Bagaimana tren pendapatan kotor, volume transaksi,
-- rata-rata belanja, dan rata-rata diskon per bulan?
SELECT
    TO_CHAR(DATE_TRUNC('month', purchase_date), 'YYYY-MM') as sales_month,
    COUNT(purchase_id) AS total_transactions,
    SUM(total_amount) AS gross_revenue,
    ROUND(AVG(total_amount), 2) AS avg_order_value,
    ROUND(AVG(discount_percent), 1) AS avg_discount_pct
FROM purchases
GROUP BY DATE_TRUNC('month', purchase_date)
ORDER BY sales_month;

--QUERY 2 (JOIN 3+ tabel): Siapa saja 10 pelanggan dengan total belanja tertinggi beserta
-- wilayah asal dan jumlah judul game yang dibeli?
SELECT
    u.user_id,
    u.username,
    u.region,
    COUNT(pi.purchase_item_id) AS total_games_bought,
    SUM(pi.unit_price) AS total_spent
FROM users u
JOIN purchases p ON u.user_id = p.user_id
JOIN purchase_items pi ON p.purchase_id = pi.purchase_id
GROUP BY u.user_id, u.username, u.region
ORDER BY total_spent DESC, u.user_id
LIMIT 10;

--QUERY 3 (LEFT JOIN): Judul game dan studio developer mana saja di katalog yang
-- belum pernah mencatat satu pun transaksi penjualan?
-- Menguji game dengan game_id 13 dan 14 yang sengaja tidak dijual
SELECT
    g.game_id,
    g.title AS unsold_game_title,
    d.developer_name,
    d.country,
    g.base_price,
    g.release_date
FROM games g
JOIN developers d ON g.developer_id = d.developer_id
LEFT JOIN purchase_items pi ON g.game_id = pi.game_id
WHERE pi.purchase_item_id IS NULL
ORDER BY g.game_id;

--QUERY 4 (GROUP BY dengan HAVING): Genre game apa saja yang telah terjual
-- lebih dari 30 unit dan menghasilkan total pendapatan di atas $1.000?
SELECT
    gr.genre_name,
    COUNT(pi.purchase_item_id) AS units_sold,
    SUM(pi.unit_price) AS genre_revenue
FROM genres gr
JOIN game_genres gg ON gr.genre_id = gg.genre_id
JOIN purchase_items pi ON gg.game_id = pi.game_id
GROUP BY gr.genre_name
HAVING COUNT(pi.purchase_item_id) > 30
    AND SUM(pi.unit_price) > 1000.00
ORDER BY genre_revenue DESC, gr.genre_name;

--QUERY 5 (Subquery): Judul game apa saja yang memiliki harga dasar saat ini
-- di atas rata-rata harga seluruh game di katalog?
SELECT
    g.game_id,
    g.title,
    d.developer_name,
    g.base_price,
    (SELECT ROUND(AVG(base_price), 2) FROM games) AS catalog_avg_price
FROM games g
JOIN developers d ON g.developer_id = d.developer_id
WHERE g.base_price > (SELECT AVG(base_price) FROM games)
ORDER BY g.base_price DESC, g.game_id;

--QUERY 6 (Operasi himpunan - EXCEPT): Siapa saja pengguna yang meminjam game
-- melalui Family Sharing namun belum pernah membeli game sendiri?
-- (Menguji user_id 64 dan 65)
SELECT
    u.user_id,
    u.username,
    u.region,
    u.steam_wallet_balance
FROM users u
WHERE u.user_id IN (
    SELECT borrower_id FROM game_loans WHERE borrower_id IS NOT NULL
    EXCEPT
    SELECT user_id FROM purchases
)
ORDER BY u.user_id;

--QUERY 7 (JOIN 3+ tabel + agregasi sentimen ulasan):
-- Bagaimana performa katalog, jumlah ulasan, dan persentase rekomendasi
-- per studio developer?
SELECT
    d.developer_name,
    d.country,
    COUNT(DISTINCT g.game_id) AS total_titles,
    COUNT(DISTINCT r.review_id) AS total_reviews,
    COALESCE(
        ROUND(100.0 * SUM(CASE WHEN r.is_recommended THEN 1 ELSE 0 END)
        / NULLIF(COUNT(r.review_id), 0), 1), 0
    )
    AS recommendation_pct
FROM developers d
JOIN games g ON d.developer_id = g.developer_id
LEFT JOIN reviews r ON g.game_id = r.game_id
GROUP BY d.developer_name, d.country
ORDER BY recommendation_pct DESC, total_reviews DESC, d.developer_name;

--QUERY 8 (Agregasi multi-dimensi):
-- Bagaimana distribusi total pendapatan dan volume transaksi berdasarkan
-- wilayah pengguna dan metode pembayaran?
SELECT
    u.region,
    p.payment_method,
    COUNT(p.purchase_id) AS total_orders,
    SUM(p.total_amount) AS total_revenue,
    ROUND(AVG(p.total_amount), 2) AS avg_order_value
FROM users u
JOIN purchases p ON u.user_id = p.user_id
GROUP BY u.region, p.payment_method
ORDER BY u.region, total_revenue DESC, p.payment_method;

--QUERY 9 (subquery perbandingan playtime):
-- Game apa saja yang rata-rata jam bermain saat ulasan (playtime_at_review)-nya
-- di atas rata-rata global seluruh ulasan?
SELECT
    g.title AS game_title,
    COUNT(r.review_id) AS review_count,
    ROUND(AVG(r.playtime_at_review), 1) AS avg_game_playtime,
    (SELECT ROUND(AVG(playtime_at_review), 1) FROM reviews) AS global_avg_playtime
FROM games g
JOIN reviews r ON g.game_id = r.game_id
GROUP BY g.game_id, g.title
HAVING AVG(r.playtime_at_review) > (SELECT AVG(playtime_at_review) FROM reviews)
ORDER BY avg_game_playtime DESC, g.title;

--QUERY 10 (JOIN 3+ tabel + agregasi kondisional):
-- Bagaimana aktivitas peminjaman Family Sharing (aktif, dikembalikan, dicabut)
-- dan rata-rata durasi pinjam (dari peminjaman yang sudah selesai) per game beserta studio developernya?
SELECT
    g.game_id,
    g.title AS game_title,
    d.developer_name,
    COUNT(gl.loan_id) AS total_loans,
    SUM(CASE WHEN gl.status = 'ACTIVE' THEN 1 ELSE 0 END) AS active_loans,
    SUM(CASE WHEN gl.status = 'RETURNED' THEN 1 ELSE 0 END) AS returned_loans,
    SUM(CASE WHEN gl.status = 'REVOKED' THEN 1 ELSE 0 END) AS revoked_loans,
    ROUND((AVG(EXTRACT(EPOCH FROM (gl.return_date - gl.loan_date)) / 86400.0)
           FILTER (WHERE gl.return_date IS NOT NULL))::NUMERIC, 1) AS avg_loan_days
FROM games g
JOIN developers d ON g.developer_id = d.developer_id
JOIN game_loans gl ON g.game_id = gl.game_id
GROUP BY g.game_id, g.title, d.developer_name
ORDER BY total_loans DESC, avg_loan_days DESC NULLS LAST, g.game_id;
