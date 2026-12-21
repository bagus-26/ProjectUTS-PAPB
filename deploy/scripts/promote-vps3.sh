#!/usr/bin/env bash
set -euo pipefail

# Jalankan hanya di VPS 3 ketika VPS 2 (MySQL master lama) benar-benar mati.
ENV_FILE="${1:-/var/www/makanyuk/backend/.env}"
APP_DIR="$(dirname "$ENV_FILE")"
MYSQL_BIN="$(command -v mysql)"

if [[ $EUID -ne 0 ]]; then
    echo "Skrip ini harus dijalankan sebagai root." >&2
    exit 1
fi

if [[ ! -f "$ENV_FILE" ]]; then
    echo "File env tidak ditemukan: $ENV_FILE" >&2
    exit 1
fi

echo "Memutus replika lama dan mempromosikan MySQL VPS 3..."
"$MYSQL_BIN" --protocol=socket -uroot <<'SQL'
STOP REPLICA;
RESET REPLICA ALL;
SET GLOBAL super_read_only = OFF;
SET GLOBAL read_only = OFF;
SQL

cat > /etc/mysql/mysql.conf.d/zz-primary.cnf <<'CONF'
[mysqld]
bind-address = 0.0.0.0
server-id = 3

log_bin = mysql-bin
binlog_format = ROW
binlog_expire_logs_seconds = 604800
gtid_mode = ON
enforce_gtid_consistency = ON
read_only = OFF

innodb_buffer_pool_size = 64M
performance_schema = OFF
max_connections = 60
CONF

if [[ -f /etc/mysql/mysql.conf.d/zz-replica.cnf ]]; then
    mv /etc/mysql/mysql.conf.d/zz-replica.cnf /etc/mysql/mysql.conf.d/zz-replica.cnf.disabled
fi

systemctl restart mysql
"$MYSQL_BIN" --protocol=socket -uroot -e "SELECT @@hostname, @@server_id, @@read_only, @@super_read_only;"

sed -i \
    -e 's/^DB_HOST=.*/DB_HOST=127.0.0.1/' \
    -e 's/^DB_READ_HOST=.*/DB_READ_HOST=127.0.0.1/' \
    -e 's/^DB_WRITE_HOST=.*/DB_WRITE_HOST=127.0.0.1/' \
    "$ENV_FILE"

cd "$APP_DIR"
php artisan optimize:clear
php artisan config:cache
php artisan route:cache
php artisan view:cache
php artisan queue:restart

echo "VPS 3 sudah menjadi MySQL primary. Jalankan failover LB berikutnya di VPS 1."
