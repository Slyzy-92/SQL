-- DESKRIPSI: Pengisian data fiktif (>= 200 transaksi di >= 3 bulan) & 3 operasi UPDATE
--            dengan WHERE yang bermakna
-- CATATAN  : Skrip ini idempotent: seluruh tabel dikosongkan dan sequence di-reset (TRUNCATE ... RESTART IDENTITY)
--            sebelum data diisi ulang, sehingga ID selalu 1..n dan ketiga UPDATE hanya berlaku satu kali.
--            PERINGATAN: seluruh data yang ada di tabel akan HILANG.

SET search_path TO steam_store;

-- 0. RESET DATA: kosongkan semua tabel dan reset sequence (ID pada data di bawah memakai nilai tetap 1..n)
TRUNCATE TABLE
    reviews, game_loans, user_library, purchase_items, purchases,
    game_genres, genres, games, developers, users
RESTART IDENTITY CASCADE;

-- 1. DATA MASTER: developers (6 studio/developer fiktif)
INSERT INTO developers (developer_name, country, founded_year) VALUES
('Square Works', 'Japan', 2003),
('From Hardware', 'Japan', 1986),
('Capcorn Interactive', 'Japan', 1983),
('Rocksun Games', 'USA', 1998),
('CD Assignment Green', 'Poland', 1994),
('Ubihard', 'France', 1986);

-- 2. DATA MASTER: genres (10 genre)
INSERT INTO genres (genre_name) VALUES
('Action'),
('Adventure'),
('Open World'),
('Horror'),
('Shooter'),
('RPG'),
('Fantasy'),
('Soulslike'),
('Visual Novel'),
('Sci-Fi');

-- 3. DATA MASTER: games (14 judul fiktif; ID 13 & 14 sengaja belum terjual untuk uji LEFT JOIN)
INSERT INTO games (developer_id, title, base_price, release_date) VALUES
(1, 'Final Reality 16', 59.99, '2024-09-17'),
(2, 'Elden Souls', 49.99, '2022-02-25'),
(2, 'Dark Cinders III', 39.99, '2016-04-12'),
(3, 'Resident Good Biohazard', 49.99, '2017-01-24'),
(3, 'Resident Good Town', 49.99, '2021-05-07'),
(3, 'Monster Killer Wilds', 59.99, '2025-02-28'),
(3, 'Ace Lawyer: Phoenix Fly', 29.99, '2005-12-23'),
(4, 'SF Noire', 39.99, '2011-05-17'),
(4, 'Friend', 19.99, '2006-10-17'),
(4, 'Grand Buy Auto V', 59.99, '2013-09-17'),
(4, 'Blue Alive Redemption II', 59.99, '2019-11-05'),
(5, 'Cyberpunk 2088', 59.99, '2020-10-10'),
(5, 'The Wizard 3', 49.99, '2015-05-19'),
(6, 'Watch Cats', 29.99, '2014-05-27');

-- 4. TABEL PENGHUBUNG (M:N): game_genres
INSERT INTO game_genres (game_id, genre_id) VALUES
(1, 1), (1, 6), (1, 7),
(2, 1), (2, 2), (2, 3), (2, 6), (2, 7), (2, 8),
(3, 1), (3, 2), (3, 6), (3, 7), (3, 8),
(4, 4), (4, 5),
(5, 4), (5, 5),
(6, 1), (6, 6),
(7, 2), (7, 9),
(8, 1), (8, 2), (8, 3), (8, 5),
(9, 1), (9, 2), (9, 3),
(10, 1), (10, 2), (10, 3), (10, 5),
(11, 1), (11, 2), (11, 3), (11, 5),
(12, 1), (12, 5), (12, 6), (12, 10),
(13, 1), (13, 3), (13, 6), (13, 7),
(14, 1), (14, 2), (14, 3), (14, 5);

-- 5. DATA MASTER: users (65 pemain fiktif; ID 64 & 65 khusus peminjam tanpa pembelian)
INSERT INTO users (username, email, region, created_at, steam_wallet_balance)
SELECT
    'player' || LPAD(gs::TEXT, 2, '0'),
    'player' || LPAD(gs::TEXT, 2, '0') || '@example-steam.test',
    CASE (gs % 5)
        WHEN 0 THEN 'Southeast Asia'
        WHEN 1 THEN 'North America'
        WHEN 2 THEN 'Europe'
        WHEN 3 THEN 'East Asia'
        ELSE 'South America'
    END,
    TIMESTAMP '2025-01-01 08:00:00' + (gs * INTERVAL '5 days'),
    ROUND((15 + (gs * 7 % 85))::NUMERIC, 2)
FROM generate_series(1, 65) AS gs;

-- 6. TRANSAKSI UTAMA: purchases (240 baris tersebar di 4 bulan: Jan - Apr 2026)
-- Menggunakan user_id 1..63 agar user 64 & 65 tetap menjadi peminjam tanpa pembelian,
-- serta game_id 1..12 agar game 13 & 14 tetap belum terjual (uji LEFT JOIN)
-- CATATAN: data fiktif; pembelian ber-metode 'Steam Wallet' tidak mengurangi steam_wallet_balance pengguna.
INSERT INTO purchases (user_id, purchase_date, total_amount, payment_method, discount_percent)
SELECT
    ((gs * 11) % 63) + 1 AS user_id,
    TIMESTAMP '2026-01-01 09:00:00'
        + ((gs - 1) * INTERVAL '12 hours')
        + ((gs % 5) * INTERVAL '17 minutes') AS purchase_date,
    ROUND(
        g.base_price * (1 - (CASE WHEN gs % 4 = 0 THEN 20 WHEN gs % 6 = 0 THEN 10 ELSE 0 END) / 100.0),
        2
    ) AS total_amount,
    CASE (gs % 3)
        WHEN 0 THEN 'Steam Wallet'
        WHEN 1 THEN 'Credit Card'
        ELSE 'PayPal'
    END AS payment_method,
    CASE
        WHEN gs % 4 = 0 THEN 20.00
        WHEN gs % 6 = 0 THEN 10.00
        ELSE 0.00
    END AS discount_percent
FROM generate_series(1, 240) AS gs
JOIN games g ON g.game_id = ((gs * 5) % 12) + 1;

-- 7. DETAIL TRANSAKSI: purchase_items
-- rn = urutan pembelian = nomor gs pada langkah 6, sehingga game_id selalu konsisten dengan harga di purchases
-- walaupun nilai SERIAL purchase_id tidak dimulai dari 1.
INSERT INTO purchase_items (purchase_id, game_id, unit_price)
SELECT
    p.purchase_id,
    ((p.rn * 5) % 12) + 1 AS game_id,
    p.total_amount
FROM (
    SELECT
        purchase_id,
        total_amount,
        ROW_NUMBER() OVER (ORDER BY purchase_date, purchase_id) AS rn
    FROM purchases
) p;

-- 8. KEPEMILIKAN GAME: user_library
INSERT INTO user_library (user_id, game_id, acquired_date, playtime_hours)
SELECT
    p.user_id,
    pi.game_id,
    MIN(p.purchase_date) AS acquired_date,
    ROUND(((p.user_id * 13 + pi.game_id * 7) % 140 + 1.5)::NUMERIC, 2) AS playtime_hours
FROM purchases p
JOIN purchase_items pi ON p.purchase_id = pi.purchase_id
GROUP BY p.user_id, pi.game_id;

-- 9. PEMINJAMAN (FAMILY SHARING): game_loans (menyertakan borrower_id 64 & 65)
-- CATATAN: status 'REVOKED' tidak diisi pada data awal, sehingga revoked_loans bernilai 0.
INSERT INTO game_loans (owner_id, borrower_id, game_id, loan_date, return_date, status)
SELECT
    ul.user_id AS owner_id,
    CASE
        WHEN rn % 3 = 0 THEN 64
        WHEN rn % 3 = 1 THEN 65
        ELSE ((ul.user_id % 63) + 1)
    END AS borrower_id,
    ul.game_id,
    ul.acquired_date + INTERVAL '3 days' AS loan_date,
    CASE
        WHEN rn % 2 = 0 THEN ul.acquired_date + INTERVAL '10 days'
        ELSE NULL
    END AS return_date,
    CASE
        WHEN rn % 2 = 0 THEN 'RETURNED'
        ELSE 'ACTIVE'
    END AS status
FROM (
    SELECT
        user_id,
        game_id,
        acquired_date,
        ROW_NUMBER() OVER (ORDER BY library_id) AS rn
    FROM user_library
    WHERE user_id <= 25
    ORDER BY library_id
    LIMIT 30
) ul
WHERE ul.user_id <> CASE
    WHEN rn % 3 = 0 THEN 64
    WHEN rn % 3 = 1 THEN 65
    ELSE ((ul.user_id % 63) + 1)
END;

-- 10. ULASAN PEMAIN: reviews (ulasan valid dengan playtime_at_review > 0)
INSERT INTO reviews (user_id, game_id, is_recommended, review_text, created_at, playtime_at_review)
SELECT
    ul.user_id,
    ul.game_id,
    CASE
        WHEN ul.game_id IN (1, 2, 10) THEN (ul.user_id % 10 <> 0)
        WHEN ul.game_id IN (3, 4, 6)  THEN (ul.user_id % 4 <> 0)
        WHEN ul.game_id IN (5, 7, 8)  THEN (ul.user_id % 2 = 0)
        ELSE (ul.user_id % 3 = 0)
    END AS is_recommended,
    CASE
        WHEN ul.user_id % 2 = 0 THEN 'Gameplay bagus, atmosfer kuat, dan sangat memuaskan untuk dimainkan.'
        ELSE 'Potensi ceritanya bagus, tetapi masih ada kendala performa dan balancing.'
    END AS review_text,
    ul.acquired_date + INTERVAL '5 days' AS created_at,
    GREATEST(1.5, ROUND((ul.playtime_hours * 0.75)::NUMERIC, 2)) AS playtime_at_review
FROM user_library ul
WHERE ul.playtime_hours > 2.0
ORDER BY ul.game_id, ul.user_id;

-- ============================================================================
-- 3 OPERASI UPDATE DENGAN WHERE YANG BERMAKNA
-- ============================================================================

-- UPDATE 1: Menyesuaikan harga dasar (potongan permanen 15%) untuk game rilisan sebelum tahun 2020
UPDATE games
SET base_price = ROUND(base_price * 0.85, 2)
WHERE release_date < DATE '2020-01-01';

-- UPDATE 2: Menambahkan bonus jam bermain (+5.5 jam) untuk pemilik game dengan genre Action/Adventure/RPG (id 1, 2, 6)
UPDATE user_library
SET playtime_hours = playtime_hours + 5.50
WHERE game_id IN (1, 2, 6)
  AND playtime_hours >= 10.00;

-- UPDATE 3: Menutup peminjaman ACTIVE yang dimulai sebelum 1 April 2026 (dianggap sudah melewati batas
--           masa pinjam 14 hari) menjadi 'RETURNED' dengan return_date = loan_date + 14 hari
UPDATE game_loans
SET status = 'RETURNED',
    return_date = loan_date + INTERVAL '14 days'
WHERE status = 'ACTIVE'
  AND loan_date < TIMESTAMP '2026-04-01 00:00:00';