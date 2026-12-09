-- Jalankan di MySQL VPS 2 (master), lalu salin dump ke VPS 3.
-- Ganti sandi dan IP sebelum menjalankan.

CREATE USER 'repl'@'10.0.0.3' IDENTIFIED WITH caching_sha2_password BY 'ganti-sandi-repl';
GRANT REPLICATION SLAVE ON *.* TO 'repl'@'10.0.0.3';
FLUSH PRIVILEGES;

-- Setelah dump dipulihkan di VPS 3, jalankan di sana:
-- CHANGE REPLICATION SOURCE TO
--   SOURCE_HOST = '10.0.0.2',
--   SOURCE_USER = 'repl',
--   SOURCE_PASSWORD = 'ganti-sandi-repl',
--   SOURCE_AUTO_POSITION = 1,
--   GET_SOURCE_PUBLIC_KEY = 1;
-- START REPLICA;
-- SHOW REPLICA STATUS\G   -- pastikan Replica_IO_Running dan SQL_Running = Yes

-- Akun aplikasi (di master; otomatis ikut replika).
CREATE DATABASE IF NOT EXISTS fastfooduts CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'makanyuk'@'10.0.0.%' IDENTIFIED BY 'ganti-sandi-database';
GRANT ALL PRIVILEGES ON fastfooduts.* TO 'makanyuk'@'10.0.0.%';
FLUSH PRIVILEGES;
