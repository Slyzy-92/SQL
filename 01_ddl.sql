--DESKRIPSI: Pembuatan tabel (3NF), constraint, index, dan 4 VIEW bisnis
--CATATAN  : Skrip ini idempotent: VIEW dan tabel lama dihapus lebih dulu (DROP ... IF EXISTS), lalu dibuat ulang.
--            PERINGATAN: seluruh data di tabel akan HILANG, dan hak akses tabel/view yang diberikan oleh
--            04_dcl.sql ikut terhapus, sehingga 04_dcl.sql perlu dijalankan ulang setelah skrip ini.

SET search_path TO steam_store;

--0. RESET: hapus objek lama agar skrip aman dijalankan berulang kali (urutan: VIEW, lalu tabel anak ke tabel induk)
DROP VIEW IF EXISTS v_family_sharing_activity;
DROP VIEW IF EXISTS v_game_reviews_summary;
DROP VIEW IF EXISTS v_top_games_sales;
DROP VIEW IF EXISTS v_monthly_revenue;

DROP TABLE IF EXISTS reviews CASCADE;
DROP TABLE IF EXISTS game_loans CASCADE;
DROP TABLE IF EXISTS user_library CASCADE;
DROP TABLE IF EXISTS purchase_items CASCADE;
DROP TABLE IF EXISTS purchases CASCADE;
DROP TABLE IF EXISTS game_genres CASCADE;
DROP TABLE IF EXISTS genres CASCADE;
DROP TABLE IF EXISTS games CASCADE;
DROP TABLE IF EXISTS developers CASCADE;
DROP TABLE IF EXISTS users CASCADE;

--1. TABEL MASTER: users
CREATE TABLE users (
    user_id SERIAL PRIMARY KEY,
    username VARCHAR(50) NOT NULL,
    email VARCHAR(100) NOT NULL,
    region VARCHAR(50) NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    --UNIQUE 1 & 2: Mencegah duplikasi username dan email antar akun Steam
    CONSTRAINT unique_username UNIQUE (username),
    CONSTRAINT unique_email UNIQUE (email)
);

--2. TABEL MASTER: developers
CREATE TABLE developers (
    developer_id SERIAL PRIMARY KEY,
    developer_name VARCHAR(100) NOT NULL,
    country VARCHAR(50) NOT NULL,
    FOUNDED_YEAR INTEGER,
    --UNIQUE 3 : Mencegah duplikasi nama developer
    CONSTRAINT unique_developer_name UNIQUE(developer_name),
    --CHECK 1 : Memastikan founded_year untuk developer berada dalam rentang tahun yang valid (1950-2026)
    CONSTRAINT check_developers_founded CHECK (founded_year >= 1950 AND founded_year <= 2026)
);

--3. TABEL MASTER: games
CREATE TABLE games (
    game_id SERIAL PRIMARY KEY,
    developer_id INTEGER NOT NULL,
    title VARCHAR(100) NOT NULL,
    base_price NUMERIC(10,2) NOT NULL,
    release_date DATE NOT NULL,
    --CHECK 2: Memastikan base_price untuk game tidak bernilai negatif
    CONSTRAINT check_games_base_price CHECK (base_price >= 0),
    --ON DELETE RESTRICT: Mencegah penghapusan studio/developer jika masih memiliki katalog game di Steam
    CONSTRAINT fk_games_developer FOREIGN KEY (developer_id)
        REFERENCES developers(developer_id)
        ON DELETE RESTRICT

);

--4. TABEL MASTER: genres
CREATE TABLE genres (
    genre_id SERIAL PRIMARY KEY,
    genre_name VARCHAR(50) NOT NULL,
    --UNIQUE 4: Mencegah duplikasi nama genre
    CONSTRAINT unique_genre_name UNIQUE(genre_name)
);

--5. TABEL PENGHUBUNG (M:N - MANY TO MANY): game_genres
CREATE TABLE game_genres (
    game_id INTEGER NOT NULL,
    genre_id INTEGER NOT NULL,
    PRIMARY KEY (game_id, genre_id),
    --ON DELETE CASCADE: Jika game atau genre dihapus, relasi penghubung otomatis dibersihkan
    CONSTRAINT fk_game_genres_game FOREIGN KEY (game_id)
        REFERENCES games(game_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_game_genres_genre FOREIGN KEY (genre_id)
        REFERENCES genres(genre_id)
        ON DELETE CASCADE
);

--6. TABEL TRANSAKSI UTAMA: purchases 
CREATE TABLE purchases (
    purchase_id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL,
    purchase_date TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    total_amount NUMERIC(10,2) NOT NULL,
    payment_method VARCHAR(50) NOT NULL,
    --CHECK 3: Memastikan total_amount untuk pembelian tidak bernilai negatif
    CONSTRAINT check_purchases_total_amount CHECK (total_amount >= 0),
    --ON DELETE RESTRICT: Melindungi integritas data pembelian pengguna
    CONSTRAINT fk_purchases_user FOREIGN KEY (user_id)
        REFERENCES users(user_id)
        ON DELETE RESTRICT
);

--7. TABEL DETAIL TRANSAKSI: purchase_items
CREATE TABLE purchase_items (
    purchase_item_id SERIAL PRIMARY KEY,
    purchase_id INTEGER NOT NULL,
    game_id INTEGER NOT NULL,
    unit_price NUMERIC(10, 2) NOT NULL,
    --CHECK 4: Memastikan unit_price untuk item pembelian tidak bernilai negatif
    CONSTRAINT check_purchase_items_unit_price CHECK (unit_price >= 0),
    --ON DELETE CASCADE: Detail struk ikut terhapus jika header transaksi dibatalkan
    CONSTRAINT fk_purchase_items_purchase FOREIGN KEY (purchase_id)
        REFERENCES purchases(purchase_id)
        ON DELETE CASCADE,
    --ON DELETE RESTRICT: Game yang sudah pernah terjual tidak bisa dihapus dari katalog Steam
    CONSTRAINT fk_purchase_items_game FOREIGN KEY (game_id)
        REFERENCES games(game_id)
        ON DELETE RESTRICT
);

--8. TABEL KEPEMILIKAN: user_library
CREATE TABLE user_library (
    library_id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL,
    game_id INTEGER NOT NULL,
    acquired_date TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    playtime_hours NUMERIC(10, 2) NOT NULL DEFAULT 0,
    --UNIQUE 5: Satu akun hanya memiliki satu entri untuk judul game yang sama di library
    CONSTRAINT unique_user_library_owner_game UNIQUE (user_id, game_id),
    --CHECK 5: Memastikan playtime_hours untuk game di library tidak bernilai negatif
    CONSTRAINT check_user_library_playtime CHECK (playtime_hours >= 0),
    --ON DELETE CASCADE: Jika akun pengguna dihapus, semua entri library terkait otomatis ikut terhapus
    CONSTRAINT fk_user_library_user FOREIGN KEY (user_id)
        REFERENCES users(user_id)
        ON DELETE CASCADE,
    --ON DELETE RESTRICT: Game yang sudah pernah ada di library pengguna tidak bisa dihapus dari katalog Steam
    CONSTRAINT fk_user_library_game FOREIGN KEY (game_id)
        REFERENCES games(game_id)
        ON DELETE RESTRICT


);

--9. TABEL PEMINJAMAN (FITUR FAMILY SHARING): game_loans
CREATE TABLE game_loans (
    loan_id SERIAL PRIMARY KEY,
    owner_id INTEGER NOT NULL,
    borrower_id INTEGER,
    game_id INTEGER NOT NULL,
    loan_date TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    return_date TIMESTAMP,
    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
    --CHECK 6: Memastikan pengguna dilarang meminjamkan game kepada dirinya sendiri
    CONSTRAINT check_game_loans_diff_users CHECK (owner_id <> borrower_id),
    --CHECK 7: Memastikan status peminjaman bernilai 'ACTIVE', 'RETURNED', atau 'REVOKED'
    CONSTRAINT check_game_loans_status CHECK (status IN ('ACTIVE', 'RETURNED', 'REVOKED')),
    --ON DELETE CASCADE: Jika akun pemilik dihapus, semua log peminjaman terkait otomatis ikut terhapus
    CONSTRAINT fk_game_loans_owner FOREIGN KEY (owner_id)
        REFERENCES users(user_id)
        ON DELETE CASCADE,
    --ON DELETE SET NULL: Jika akun peminjam dihapus, log peminjaman tetap tercatat
    CONSTRAINT fk_game_loans_borrower FOREIGN KEY (borrower_id)
        REFERENCES users(user_id)
        ON DELETE SET NULL,
    --ON DELETE RESTRICT: Game yang dipinjam tidak bisa dihapus dari katalog Steam selama peminjaman masih aktif
    CONSTRAINT fk_game_loans_game FOREIGN KEY (game_id)
        REFERENCES games(game_id)
        ON DELETE RESTRICT
    
);

--10. TABEL ULASAN: reviews
CREATE TABLE reviews (
    review_id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL,
    game_id INTEGER NOT NULL,
    is_recommended BOOLEAN NOT NULL,
    review_text TEXT,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    --UNIQUE 6: Satu akun hanya bisa memberikan satu ulasan per game di Steam
    CONSTRAINT unique_reviews_user_game UNIQUE (user_id, game_id),
    --ON DELETE CASCADE: Jika akun user dihapus, maka semua ulasan terkait otomatis ikut terhapus
    CONSTRAINT fk_reviews_user FOREIGN KEY (user_id)
        REFERENCES users(user_id)
        ON DELETE CASCADE,
    --ON DELETE CASCADE: Jika game dihapus dari katalog pengguna di Steam, semua ulasan terkait ikut terhapus
    CONSTRAINT fk_reviews_game FOREIGN KEY (game_id)
        REFERENCES games(game_id)
        ON DELETE CASCADE
);

--6 ALTER TABLE

--ALTER TABLE 1: Menambahkan kolom diskon dan validasi metode pembayaran pada transaksi:
ALTER TABLE purchases
    ADD COLUMN discount_percent NUMERIC(5, 2) NOT NULL DEFAULT 0,
    --CHECK 8: Memastikan diskon untuk pembelian tidak bernilai negatif
    ADD CONSTRAINT check_purchases_discount CHECK (discount_percent >= 0),
    --CHECK 9: Memastikan rentang diskon valid (0 - 100)
    ADD CONSTRAINT check_purchases_discount_range CHECK (discount_percent BETWEEN 0 AND 100),
    --CHECK 10: Memastikan metode pembayaran hanya bernilai 'Credit Card', 'PayPal', atau 'Steam Wallet'
    ADD CONSTRAINT check_purchases_payment_method CHECK (payment_method IN ('Credit Card', 'PayPal', 'Steam Wallet'));

--ALTER TABLE 2: Durasi bermain pengguna untuk suatu game saat memposting sebuah review untuk game tersebut
ALTER TABLE reviews
    ADD COLUMN playtime_at_review NUMERIC(10, 2) NOT NULL,
    --CHECK 11: Memastikan playtime_at_review harus lebih besar dari 0
    ADD CONSTRAINT check_reviews_playtime CHECK (playtime_at_review > 0);

-- ALTER TABLE 3: Mencegah user mereview sebuah game yang mereka tidak miliki di library mereka
ALTER TABLE reviews
    ADD CONSTRAINT fk_reviews_library_entry FOREIGN KEY (user_id, game_id)
        REFERENCES user_library(user_id, game_id)
        ON DELETE CASCADE;

--ALTER TABLE 4: Menambahkan saldo Steam Wallet pada profil pengguna
ALTER TABLE users
    ADD COLUMN steam_wallet_balance NUMERIC(10, 2) NOT NULL DEFAULT 0,
    --CHECK 12: Memastikan saldo Steam Wallet pengguna >= 0
    ADD CONSTRAINT check_users_steam_wallet_balance CHECK (steam_wallet_balance >= 0);

--ALTER TABLE 5: Memperluas batas karakter judul game untuk edisi spesial/judul panjang
ALTER TABLE games
    ALTER COLUMN title TYPE VARCHAR(255);

--ALTER TABLE 6: Memastikan tanggal pengembalian tidak mendahului tanggal peminjaman
ALTER TABLE game_loans
    --CHECK 13: Memastikan return_date tidak lebih awal dari loan_date
    ADD CONSTRAINT check_game_loans_return_date CHECK (return_date IS NULL OR return_date >= loan_date);


--4 INDEX

--INDEX 1: Mempercepat agregasi laporan pendapatan berdasarkan periode 
--tanggal transaksi
CREATE INDEX idx_purchases_purchase_date ON purchases(purchase_date);

--INDEX 2: Mempercepat pengelompokan dan kalkulasi rasio rekomendasi ulasan per game 
CREATE INDEX idx_reviews_game_id ON reviews(game_id);

--INDEX 3: Mempercepat pencarian game berdasarkan judul
CREATE INDEX idx_games_title ON games(title);

--INDEX 4: Mempercepat agregasi pengeluaran user
CREATE INDEX idx_purchases_user_id ON purchases(user_id);

-- 6 VIEW

--VIEW 1: Tren pendapatan kotor, volume transaksi, rata-rata belanja, dan rata-rata diskon per bulan
CREATE VIEW v_monthly_revenue AS
SELECT
    TO_CHAR(DATE_TRUNC('month', purchase_date), 'YYYY-MM') as sales_month,
    COUNT(purchase_id) AS total_transactions,
    SUM(total_amount) AS gross_revenue,
    ROUND(AVG(total_amount), 2) AS avg_order_value,
    ROUND(AVG(discount_percent), 1) AS avg_discount_pct
FROM purchases
GROUP BY DATE_TRUNC('month', purchase_date)
ORDER BY sales_month;

--VIEW 2: Peringkat game terlaris beserta studio pengembang dan total pendapatannya
CREATE VIEW v_top_games_sales AS
SELECT
    g.game_id,
    g.title AS game_title,
    d.developer_name,
    COUNT(pi.purchase_item_id) AS units_sold,
    COALESCE(SUM(pi.unit_price), 0) AS total_game_revenue
FROM games g
JOIN developers d ON g.developer_id = d.developer_id
LEFT JOIN purchase_items pi ON g.game_id = pi.game_id
GROUP BY g.game_id, g.title, d.developer_name
ORDER BY total_game_revenue DESC, units_sold DESC, g.game_id;

-- VIEW 3: Rekapitulasi ulasan pemain (persentase rekomendasi & rata-rata jam bermain)
CREATE VIEW v_game_reviews_summary AS
WITH review_stats AS (
    SELECT
        g.game_id,
        g.title AS game_title,
        COUNT(r.review_id) AS total_reviews,
        COALESCE(
            ROUND(100.0 * SUM(CASE WHEN r.is_recommended THEN 1 ELSE 0 END) / NULLIF(COUNT(r.review_id), 0), 1),
            0
        ) AS recommendation_pct,
        COALESCE(ROUND(AVG(r.playtime_at_review), 1), 0) AS avg_playtime_at_review
    FROM games g
    LEFT JOIN reviews r ON g.game_id = r.game_id
    GROUP BY g.game_id, g.title
)
SELECT
    game_id,
    game_title,
    total_reviews,
    recommendation_pct,
    CASE
        WHEN total_reviews = 0 THEN 'No User Review'
        WHEN total_reviews < 10 THEN total_reviews || ' user reviews'
        WHEN recommendation_pct >= 95 AND total_reviews >= 500 THEN 'Overwhelmingly Positive'
        WHEN recommendation_pct >= 80 AND total_reviews >= 50 THEN 'Very Positive'
        WHEN recommendation_pct >= 80 THEN 'Positive'
        WHEN recommendation_pct >= 70 THEN 'Mostly Positive'
        WHEN recommendation_pct >= 40 THEN 'Mixed'
        WHEN recommendation_pct >= 20 THEN 'Mostly Negative'
        WHEN total_reviews >= 500 THEN 'Overwhelmingly Negative'
        WHEN total_reviews >= 50 THEN 'Very Negative'
        ELSE 'Negative'
    END AS steam_review_label,
    avg_playtime_at_review
FROM review_stats
ORDER BY recommendation_pct DESC, total_reviews DESC, game_id;


-- VIEW 4: Statistik aktivitas peminjaman (Family Sharing) dan rata-rata durasi pinjam (hanya peminjaman yang sudah selesai)
CREATE VIEW v_family_sharing_activity AS
SELECT
    g.game_id,
    g.title AS game_title,
    COUNT(gl.loan_id) AS total_loans,
    SUM(CASE WHEN gl.status = 'ACTIVE' THEN 1 ELSE 0 END) AS active_loans,
    SUM(CASE WHEN gl.status = 'RETURNED' THEN 1 ELSE 0 END) AS returned_loans,
    SUM(CASE WHEN gl.status = 'REVOKED' THEN 1 ELSE 0 END) AS revoked_loans,
    --Hanya peminjaman yang sudah selesai (return_date terisi) yang dihitung agar hasil deterministik
    --(tidak bergantung CURRENT_TIMESTAMP). NULL = belum ada peminjaman yang selesai untuk game tersebut.
    ROUND((AVG(EXTRACT(EPOCH FROM (gl.return_date - gl.loan_date)) / 86400.0)
           FILTER (WHERE gl.return_date IS NOT NULL))::NUMERIC, 1) AS avg_loan_days
FROM games g
JOIN game_loans gl ON g.game_id = gl.game_id
GROUP BY g.game_id, g.title
ORDER BY total_loans DESC, g.game_id;

--VIEW 5: Pendapatan dan volume transaksi berdasarkan region (wilayah) pengguna dan metode pembayaran
CREATE VIEW v_region_payment_sales AS
SELECT
    u.region,
    p.payment_method,
    COUNT(p.purchase_id) AS total_transactions,
    SUM(p.total_amount) AS total_revenue,
    ROUND(AVG(p.total_amount), 2) AS avg_order_value
FROM users u
JOIN purchases p ON u.user_id = p.user_id
GROUP BY u.region, p.payment_method
ORDER BY total_revenue DESC, u.region, p.payment_method;

--VIEW 6: Kinerja penjualan dan jumlah judul game per genre
CREATE VIEW v_genre_performance AS
SELECT
    gn.genre_id,
    gn.genre_name,
    COUNT(DISTINCT gg.game_id) AS total_games,
    COUNT(pi.purchase_item_id) AS units_sold,
    COALESCE(SUM(pi.unit_price), 0) AS total_genre_revenue
FROM genres gn
LEFT JOIN game_genres gg ON gn.genre_id = gg.genre_id
LEFT JOIN purchase_items pi ON gg.game_id = pi.game_id
GROUP BY gn.genre_id, gn.genre_name
ORDER BY total_genre_revenue DESC, units_sold DESC, gn.genre_id;