#!/usr/bin/env bash
set -euo pipefail

# Jalankan hanya setelah VPS 2 dimatikan/difence melalui panel Rumahweb.
CONFIRMATION="${1:-}"
ENV_FILE="${2:-/var/www/makanyuk/backend/.env}"
APP_DIR="$(dirname "$ENV_FILE")"

if [[ $EUID -ne 0 ]]; then
    echo "Skrip ini harus dijalankan sebagai root." >&2
    exit 1
fi

if [[ "$CONFIRMATION" != "--confirm-vps2-fenced" ]]; then
    echo "VPS 2 harus dimatikan/difence dahulu melalui panel provider." >&2
    echo "Jalankan ulang dengan argumen --confirm-vps2-fenced setelah itu." >&2
    exit 1
fi

if [[ ! -f "$ENV_FILE" ]]; then
    echo "File env tidak ditemukan: $ENV_FILE" >&2
    exit 1
fi

if [[ ! -f "$APP_DIR/artisan" ]]; then
    echo "File artisan tidak ditemukan di $APP_DIR" >&2
    exit 1
fi

if ! command -v mysql >/dev/null 2>&1; then
    echo "Klien MySQL tidak ditemukan." >&2
    exit 1
fi
MYSQL_BIN="$(command -v mysql)"

READ_ONLY="$("$MYSQL_BIN" --protocol=socket -uroot -Nse 'SELECT @@read_only')"
if [[ "$READ_ONLY" != "1" ]]; then
    echo "MySQL VPS 3 tidak dalam mode read-only; promosi dibatalkan." >&2
    exit 1
fi

if ! "$MYSQL_BIN" --protocol=socket -uroot -Nse \
    "SELECT 1 FROM information_schema.schemata WHERE schema_name = 'fastfooduts'" | grep -qx '1'; then
    echo "Database fastfooduts tidak ditemukan di VPS 3." >&2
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
