#!/usr/bin/env bash
set -euo pipefail

APP_DIR="${1:-/var/www/makanyuk/backend}"
ENV_FILE="$APP_DIR/.env"
BACKUP_DIR="/var/backups/makanyuk"
RETENTION_DAYS=14

if [[ ! -f "$ENV_FILE" ]]; then
  echo "File .env tidak ditemukan di $ENV_FILE" >&2
  exit 1
fi

baca_env() {
  local kunci="$1"
  local nilai
  nilai=$(grep -E "^${kunci}=" "$ENV_FILE" | tail -n 1 | cut -d= -f2- || true)
  nilai="${nilai%\"}"
  nilai="${nilai#\"}"
  nilai="${nilai%\'}"
  nilai="${nilai#\'}"
  printf '%s' "$nilai"
}

DB_HOST="${DB_HOST_OVERRIDE:-$(baca_env DB_HOST)}"
DB_PORT="${DB_PORT_OVERRIDE:-$(baca_env DB_PORT)}"
DB_NAME="$(baca_env DB_DATABASE)"
DB_USER="$(baca_env DB_USERNAME)"
DB_PASS="$(baca_env DB_PASSWORD)"

DB_HOST="${DB_HOST:-127.0.0.1}"
DB_PORT="${DB_PORT:-3306}"

if [[ -z "$DB_NAME" || -z "$DB_USER" ]]; then
  echo "Konfigurasi DB_DATABASE / DB_USERNAME tidak lengkap di $ENV_FILE" >&2
  exit 1
fi

install -d -m 700 "$BACKUP_DIR"

STAMP="$(date +%Y%m%d_%H%M%S)"
TARGET_FILE="$BACKUP_DIR/${DB_NAME}_${STAMP}.sql.gz"
TMP_FILE="${TARGET_FILE}.tmp"

MYSQL_PWD="$DB_PASS" mysqldump \
  --host="$DB_HOST" \
  --port="$DB_PORT" \
  --user="$DB_USER" \
  --single-transaction \
  --quick \
  --routines \
  --triggers \
  --set-gtid-purged=OFF \
  "$DB_NAME" | gzip -c > "$TMP_FILE"

if [[ ! -s "$TMP_FILE" ]]; then
  rm -f "$TMP_FILE"
  echo "Hasil mysqldump kosong" >&2
  exit 1
fi

mv "$TMP_FILE" "$TARGET_FILE"
chmod 600 "$TARGET_FILE"

# Simpan backup maksimal 14 hari terakhir
find "$BACKUP_DIR" -type f -name '*.sql.gz' -mtime +"$RETENTION_DAYS" -delete

echo "Backup berhasil: $TARGET_FILE ($(wc -c < "$TARGET_FILE") bytes)"
