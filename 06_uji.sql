-- DESKRIPSI: Pengujian integritas data (CHECK, UNIQUE, FK), transaksi ACID,
--            dan hak akses role DCL (steam_store_app & dashboard_reader)

--PRASYARAT: Uji 1-5 dapat dijalankan oleh steam_store_admin. Uji 6 (DCL) memakai SET ROLE sehingga harus
--            dijalankan oleh SUPERUSER (mis. postgres) setelah 04_dcl.sql; jika tidak, Uji 6 dilewati (SKIP).

SET search_path TO steam_store;

-- UJI 1: Verifikasi integritas struktur & jumlah baris seluruh tabel utama
DO $$
DECLARE
    v_users INTEGER;
    v_games INTEGER;
    v_purchases INTEGER;
    v_reviews INTEGER;
    v_loans INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_users FROM users;
    SELECT COUNT(*) INTO v_games FROM games;
    SELECT COUNT(*) INTO v_purchases FROM purchases;
    SELECT COUNT(*) INTO v_reviews FROM reviews;
    SELECT COUNT(*) INTO v_loans FROM game_loans;

    IF v_users < 60 OR v_games < 14 OR v_purchases < 200 OR v_reviews < 200 OR v_loans < 30 THEN
        RAISE EXCEPTION 'FAIL [Uji 1]: Populasi data tidak sesuai ekspektasi!';
    END IF;

    RAISE NOTICE 'PASS [Uji 1]: Populasi data terverifikasi (Users=%, Games=%, Purchases=%, Reviews=%, Loans=%).',
        v_users, v_games, v_purchases, v_reviews, v_loans;
END $$;

-- UJI 2: Pelanggaran CHECK constraint (harga negatif & diskon > 100% atau diskon < 0%)
-- 2a. Harga dasar game negatif (check_games_base_price)
DO $$
BEGIN
    INSERT INTO games (developer_id, title, base_price, release_date)
    VALUES (1, 'Invalid Negative Price Game', -15.00, '2026-01-01');
    RAISE EXCEPTION 'FAIL [Uji 2a]: Seharusnya menolak base_price negatif!';
EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'PASS [Uji 2a]: CHECK constraint menolak harga game negatif (base_price < 0).';
END $$;

-- 2b. Persentase diskon pembelian di atas 100% (check_purchases_discount_range)
DO $$
BEGIN
    INSERT INTO purchases (user_id, total_amount, payment_method, discount_percent)
    VALUES (1, 29.99, 'PayPal', 120.00);
    RAISE EXCEPTION 'FAIL [Uji 2b]: Seharusnya menolak discount_percent > 100%%!';
EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'PASS [Uji 2b]: CHECK constraint menolak persentase diskon di atas 100%%.';
END $$;

-- 2c. Persentase diskon pembelian negatif < 0% (check_purchases_discount)
DO $$
BEGIN
    INSERT INTO purchases (user_id, total_amount, payment_method, discount_percent)
    VALUES (1, 29.99, 'PayPal', -10.00);
    RAISE EXCEPTION 'FAIL [Uji 2c]: Seharusnya menolak discount_percent < 0%%!';
EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'PASS [Uji 2c]: CHECK constraint menolak persentase diskon negatif (< 0%%).';
END $$;

-- UJI 3: Pelanggaran seluruh 6 UNIQUE constraint pada 01_ddl.sql
-- 3a. UNIQUE 1: Duplikasi username pada tabel users (unique_username)
DO $$
DECLARE
    v_existing_username VARCHAR(50);
BEGIN
    SELECT username INTO v_existing_username FROM users WHERE user_id = 1;

    INSERT INTO users (username, email, region)
    VALUES (v_existing_username, 'unique_email_test@steam.test', 'Southeast Asia');
    RAISE EXCEPTION 'FAIL [Uji 3a]: Seharusnya menolak duplikasi username!';
EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'PASS [Uji 3a]: UNIQUE constraint menolak duplikasi username pada users.';
END $$;

-- 3b. UNIQUE 2: Duplikasi email pada tabel users (unique_email)
DO $$
DECLARE
    v_existing_email VARCHAR(100);
BEGIN
    SELECT email INTO v_existing_email FROM users WHERE user_id = 1;

    INSERT INTO users (username, email, region)
    VALUES ('unique_user_test_999', v_existing_email, 'Southeast Asia');
    RAISE EXCEPTION 'FAIL [Uji 3b]: Seharusnya menolak duplikasi email!';
EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'PASS [Uji 3b]: UNIQUE constraint menolak duplikasi email pada users.';
END $$;

-- 3c. UNIQUE 3: Duplikasi developer_name pada tabel developers (unique_developer_name)
DO $$
DECLARE
    v_existing_dev VARCHAR(100);
BEGIN
    SELECT developer_name INTO v_existing_dev FROM developers WHERE developer_id = 1;

    INSERT INTO developers (developer_name, country, founded_year)
    VALUES (v_existing_dev, 'Japan', 2005);
    RAISE EXCEPTION 'FAIL [Uji 3c]: Seharusnya menolak duplikasi developer_name!';
EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'PASS [Uji 3c]: UNIQUE constraint menolak duplikasi nama developer.';
END $$;

-- 3d. UNIQUE 4: Duplikasi genre_name pada tabel genres (unique_genre_name)
DO $$
DECLARE
    v_existing_genre VARCHAR(50);
BEGIN
    SELECT genre_name INTO v_existing_genre FROM genres WHERE genre_id = 1;

    INSERT INTO genres (genre_name)
    VALUES (v_existing_genre);
    RAISE EXCEPTION 'FAIL [Uji 3d]: Seharusnya menolak duplikasi genre_name!';
EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'PASS [Uji 3d]: UNIQUE constraint menolak duplikasi nama genre.';
END $$;

-- 3e. UNIQUE 5: Duplikasi (user_id, game_id) pada tabel user_library (unique_user_library_owner_game)
DO $$
DECLARE
    v_uid INTEGER;
    v_gid INTEGER;
BEGIN
    SELECT user_id, game_id INTO v_uid, v_gid FROM user_library LIMIT 1;

    INSERT INTO user_library (user_id, game_id, playtime_hours)
    VALUES (v_uid, v_gid, 5.0);
    RAISE EXCEPTION 'FAIL [Uji 3e]: Seharusnya menolak duplikasi game di user_library!';
EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'PASS [Uji 3e]: UNIQUE constraint mencegah duplikasi (user_id, game_id) pada user_library.';
END $$;

-- 3f. UNIQUE 6: Duplikasi (user_id, game_id) pada tabel reviews (unique_reviews_user_game)
DO $$
DECLARE
    v_uid INTEGER;
    v_gid INTEGER;
BEGIN
    SELECT user_id, game_id INTO v_uid, v_gid FROM reviews LIMIT 1;

    INSERT INTO reviews (user_id, game_id, is_recommended, review_text, playtime_at_review)
    VALUES (v_uid, v_gid, TRUE, 'Duplicate review test', 12.5);
    RAISE EXCEPTION 'FAIL [Uji 3f]: Seharusnya menolak lebih dari 1 ulasan per user-game!';
EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'PASS [Uji 3f]: UNIQUE constraint mencegah ulasan ganda (user_id, game_id) pada reviews.';
END $$;

-- UJI 4: Pelanggaran FOREIGN KEY constraint (referensi user_id & review tanpa kepemilikan library)
-- 4a. Transaksi dengan user_id tidak terdaftar (fk_purchases_user)
DO $$
BEGIN
    INSERT INTO purchases (user_id, total_amount, payment_method)
    VALUES (99999, 49.99, 'PayPal');
    RAISE EXCEPTION 'FAIL [Uji 4a]: Seharusnya menolak transaksi dengan user_id tidak terdaftar!';
EXCEPTION WHEN foreign_key_violation THEN
    RAISE NOTICE 'PASS [Uji 4a]: FOREIGN KEY constraint menolak transaksi dengan user_id fiktif.';
END $$;

-- 4b. Ulasan oleh user yang belum memiliki game tersebut di user_library (fk_reviews_library_entry)
DO $$
DECLARE
    v_uid INTEGER;
    v_gid INTEGER;
BEGIN
    SELECT u.user_id, g.game_id INTO v_uid, v_gid
    FROM users u CROSS JOIN games g
    WHERE NOT EXISTS (
        SELECT 1 FROM user_library ul
        WHERE ul.user_id = u.user_id AND ul.game_id = g.game_id
    )
    LIMIT 1;

    INSERT INTO reviews (user_id, game_id, is_recommended, review_text, playtime_at_review)
    VALUES (v_uid, v_gid, TRUE, 'Review without owning game', 2.0);
    RAISE EXCEPTION 'FAIL [Uji 4b]: Seharusnya menolak ulasan untuk game yang tidak dimiliki di library!';
EXCEPTION WHEN foreign_key_violation THEN
    RAISE NOTICE 'PASS [Uji 4b]: COMPOSITE FK (fk_reviews_library_entry) mencegah ulasan tanpa kepemilikan game.';
END $$;

-- UJI 5: Simulasi transaksi atomik (ROLLBACK otomatis jika langkah kedua gagal)
DO $$
DECLARE
    v_balance_before NUMERIC(10,2);
    v_balance_after NUMERIC(10,2);
BEGIN
    SELECT steam_wallet_balance INTO v_balance_before FROM users WHERE user_id = 1;

    BEGIN
        UPDATE users SET steam_wallet_balance = steam_wallet_balance - 10.00 WHERE user_id = 1;
        -- Sengaja picu error pada langkah kedua (purchase_id fiktif)
        INSERT INTO purchase_items (purchase_id, game_id, unit_price)
        VALUES (999999, 1, 10.00);
    EXCEPTION WHEN foreign_key_violation THEN
        -- Sub-blok otomatis melakukan rollback atas UPDATE saldo di atas
        NULL;
    END;

    SELECT steam_wallet_balance INTO v_balance_after FROM users WHERE user_id = 1;

    IF v_balance_before <> v_balance_after THEN
        RAISE EXCEPTION 'FAIL [Uji 5]: Saldo berubah padahal transaksi gagal!';
    END IF;

    RAISE NOTICE 'PASS [Uji 5]: Atomisitas transaksi terjaga (saldo tetap % setelah rollback).', v_balance_after;
END $$;

SELECT (SELECT rolsuper FROM pg_roles WHERE rolname = current_user) AS is_superuser \gset
\if :is_superuser

-- UJI 6: Pengujian Keamanan DCL (steam_store_app & dashboard_reader)
-- 6a. steam_store_app dilarang melakukan DELETE
SET ROLE steam_store_app;
DO $$
BEGIN
    DELETE FROM steam_store.genres WHERE genre_id = 1;
    RAISE EXCEPTION 'FAIL [Uji 6a]: steam_store_app seharusnya dilarang DELETE!';
EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS [Uji 6a]: Role steam_store_app diblokir dari operasi DELETE.';
END $$;
RESET ROLE;

-- 6b. dashboard_reader boleh membaca VIEW (via steam_store_report), dilarang membaca tabel dasar
SET ROLE dashboard_reader;
DO $$
DECLARE
    v_rows INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_rows FROM steam_store.v_monthly_revenue;
    RAISE NOTICE 'PASS [Uji 6b]: dashboard_reader berhasil membaca VIEW (% baris).', v_rows;
END $$;

DO $$
BEGIN
    PERFORM * FROM steam_store.users LIMIT 1;
    RAISE EXCEPTION 'FAIL [Uji 6c]: dashboard_reader seharusnya diblokir dari tabel dasar users!';
EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS [Uji 6c]: dashboard_reader diblokir dari akses langsung ke tabel dasar.';
END $$;
RESET ROLE;

\else
\echo 'SKIP [Uji 6]: pengujian DCL memerlukan superuser (SET ROLE). Jalankan ulang sebagai postgres setelah 04_dcl.sql.'
\endif
