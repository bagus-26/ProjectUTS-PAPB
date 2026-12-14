-- Jalankan di MySQL VPS 2 (master). Ganti sandi sebelum dipakai.
-- Pastikan SHOW MASTER STATUS -> Binlog_Do_DB kosong.

CREATE DATABASE IF NOT EXISTS fastfooduts CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE USER 'repl'@'10.0.167.43' IDENTIFIED WITH caching_sha2_password BY 'ganti-sandi-repl';
GRANT REPLICATION SLAVE ON *.* TO 'repl'@'10.0.167.43';

CREATE USER 'makanyuk'@'localhost' IDENTIFIED BY 'ganti-sandi-database';
CREATE USER 'makanyuk'@'10.0.167.%' IDENTIFIED BY 'ganti-sandi-database';
GRANT ALL PRIVILEGES ON fastfooduts.* TO 'makanyuk'@'localhost';
GRANT ALL PRIVILEGES ON fastfooduts.* TO 'makanyuk'@'10.0.167.%';

FLUSH PRIVILEGES;

-- Setelah dump/instalasi di VPS 3, jalankan di sana:
-- CHANGE REPLICATION SOURCE TO
--   SOURCE_HOST = '10.0.167.56',
--   SOURCE_USER = 'repl',
--   SOURCE_PASSWORD = 'ganti-sandi-repl',
--   SOURCE_AUTO_POSITION = 1,
--   GET_SOURCE_PUBLIC_KEY = 1;
-- START REPLICA;
-- SHOW REPLICA STATUS\G
--
-- Buat juga user baca lokal di replica (server read_only):
-- CREATE USER 'makanyuk'@'localhost' IDENTIFIED BY 'ganti-sandi-database';
-- GRANT ALL PRIVILEGES ON fastfooduts.* TO 'makanyuk'@'localhost';
