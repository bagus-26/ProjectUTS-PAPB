#!/usr/bin/env bash
# Watchdog HA otomatis di VPS 3 (Replica -> Primary saat VPS 2 mati,
# lalu koordinasi failback GTID tanpa kehilangan data saat VPS 2 pulih).
set -uo pipefail

ENV_APP="/var/www/makanyuk/backend/.env"
ENV_HA="/etc/makanyuk-ha.env"

if [ ! -f "$ENV_APP" ] || [ ! -f "$ENV_HA" ]; then
    echo "[ha-vps3] File konfigurasi $ENV_APP atau $ENV_HA tidak ditemukan." >&2
    exit 1
fi

# shellcheck disable=SC1090
source "$ENV_HA"

APP_DIR="/var/www/makanyuk/backend"
VPS2_IP="${VPS2_IP:-10.0.167.56}"
VPS3_IP="${VPS3_IP:-10.0.167.43}"
REPL_USER="${REPL_USER:-repl_ha}"
REPL_PASSWORD="${REPL_PASSWORD:-}"
DB_USER="${DB_USER:-makanyuk}"
FAIL_THRESHOLD="${FAIL_THRESHOLD:-3}"

get_env() {
    local key="$1"
    grep -E "^${key}=" "$ENV_APP" | tail -n 1 | cut -d= -f2- | tr -d '\r'
}

DB_PASSWORD="$(get_env DB_PASSWORD)"
REDIS_HOST="$(get_env REDIS_HOST)"
REDIS_PASSWORD="$(get_env REDIS_PASSWORD)"
REDIS_PORT="$(get_env REDIS_PORT)"
REDIS_PORT="${REDIS_PORT:-6379}"

log() {
    echo "[ha-vps3] $(date '+%Y-%m-%d %H:%M:%S') $*"
}

redis_cmd() {
    if [ -n "$REDIS_PASSWORD" ] && [ "$REDIS_PASSWORD" != "null" ]; then
        timeout 2 env REDISCLI_AUTH="$REDIS_PASSWORD" redis-cli -h "$REDIS_HOST" -p "$REDIS_PORT" --raw "$@" 2>/dev/null
    else
        timeout 2 redis-cli -h "$REDIS_HOST" -p "$REDIS_PORT" --raw "$@" 2>/dev/null
    fi
}

check_vps2_mysql() {
    timeout 2 mysql -h "$VPS2_IP" -u "$DB_USER" -p"$DB_PASSWORD" --connect-timeout=1 -NBe "SELECT 1" >/dev/null 2>&1
}

set_env_write_host() {
    local target="$1"
    if grep -q '^DB_WRITE_HOST=' "$ENV_APP"; then
        sed -i "s|^DB_WRITE_HOST=.*|DB_WRITE_HOST=${target}|" "$ENV_APP"
    else
        printf '\nDB_WRITE_HOST=%s\n' "$target" >> "$ENV_APP"
    fi
    (
        cd "$APP_DIR"
        php artisan config:cache >/dev/null 2>&1 || true
        chown www-data:www-data bootstrap/cache/config.php 2>/dev/null || true
    )
    systemctl reload php8.3-fpm 2>/dev/null || systemctl reload php-fpm 2>/dev/null || true
    systemctl restart makanyuk-queue 2>/dev/null || true
}

current_role() {
    local ro
    ro="$(mysql -NBe "SELECT @@read_only;" 2>/dev/null || echo "1")"
    if [ "$ro" = "0" ]; then
        echo "primary"
    else
        echo "replica"
    fi
}

promote_to_primary() {
    log "VPS 2 MySQL ($VPS2_IP) tidak merespons $FAIL_THRESHOLD kali berturut-turut. Mempromosikan VPS 3 menjadi PRIMARY..."
    mysql -e "STOP REPLICA; SET GLOBAL super_read_only = OFF; SET GLOBAL read_only = OFF;"
    set_env_write_host "127.0.0.1"
    redis_cmd SET makanyuk:ha:primary "server-3" >/dev/null || true
    redis_cmd SET makanyuk:ha:promoted_at "$(date -Iseconds)" >/dev/null || true
    redis_cmd DEL makanyuk:ha:failback_stage makanyuk:ha:server3_final_gtid >/dev/null || true
    log "VPS 3 berhasil dipromosikan menjadi PRIMARY (read_only=OFF, DB_WRITE_HOST=127.0.0.1)."
}

reattach_as_replica() {
    log "Mengembalikan VPS 3 sebagai REPLICA dari VPS 2 ($VPS2_IP)..."
    mysql -e "
        STOP REPLICA;
        RESET REPLICA ALL;
        CHANGE REPLICATION SOURCE TO
            SOURCE_HOST='${VPS2_IP}',
            SOURCE_USER='${REPL_USER}',
            SOURCE_PASSWORD='${REPL_PASSWORD}',
            SOURCE_AUTO_POSITION=1,
            GET_SOURCE_PUBLIC_KEY=1;
        SET GLOBAL super_read_only = OFF;
        SET GLOBAL read_only = ON;
        START REPLICA;
    "
    set_env_write_host "$VPS2_IP"
    log "VPS 3 kembali menjadi REPLICA dari VPS 2 (read_only=ON, DB_WRITE_HOST=${VPS2_IP})."
}

ROLE="$(current_role)"
FAIL_COUNT=0
log "Memulai watchdog HA VPS 3. Peran awal: ${ROLE}, threshold=${FAIL_THRESHOLD}."

while true; do
    if [ "$ROLE" = "replica" ]; then
        if check_vps2_mysql; then
            if [ "$FAIL_COUNT" -gt 0 ]; then
                log "VPS 2 MySQL kembali terhubung (reset fail_count dari $FAIL_COUNT)."
            fi
            FAIL_COUNT=0
            PRIMARY_STATE="$(redis_cmd GET makanyuk:ha:primary || true)"
            if [ -z "$PRIMARY_STATE" ]; then
                redis_cmd SET makanyuk:ha:primary "server-2" >/dev/null || true
            fi
        else
            FAIL_COUNT=$((FAIL_COUNT + 1))
            log "Deteksi gagal ke VPS 2 MySQL (${FAIL_COUNT}/${FAIL_THRESHOLD})."
            if [ "$FAIL_COUNT" -ge "$FAIL_THRESHOLD" ]; then
                if promote_to_primary; then
                    ROLE="primary"
                    FAIL_COUNT=0
                else
                    log "GAGAL mempromosikan VPS 3; akan dicoba lagi pada siklus berikutnya."
                fi
            fi
        fi
        sleep 2
    else
        # ROLE = primary: pantau permintaan failback dari VPS 2.
        STAGE="$(redis_cmd GET makanyuk:ha:failback_stage || true)"
        if [ "$STAGE" = "vps2_caught_up" ] && check_vps2_mysql; then
            log "Menerima sinyal vps2_caught_up. Membekukan penulisan VPS 3 sementara untuk sinkronisasi GTID akhir..."
            mysql -e "SET GLOBAL super_read_only = ON; SET GLOBAL read_only = ON;"
            FINAL_GTID="$(mysql -NBe "SELECT REPLACE(@@global.gtid_executed, '\n', '');" | tr -d '[:space:]')"
            redis_cmd SET makanyuk:ha:server3_final_gtid "$FINAL_GTID" EX 60 >/dev/null || true
            redis_cmd SET makanyuk:ha:failback_stage "vps3_frozen" EX 60 >/dev/null || true
            log "VPS 3 dibekukan dengan FINAL_GTID=${FINAL_GTID}. Menunggu VPS 2 mengambil alih primary..."

            SWITCHED=0
            for _ in $(seq 1 30); do
                PRIMARY_NOW="$(redis_cmd GET makanyuk:ha:primary || true)"
                if [ "$PRIMARY_NOW" = "server-2" ]; then
                    SWITCHED=1
                    break
                fi
                sleep 0.5
            done

            if [ "$SWITCHED" = "1" ]; then
                if reattach_as_replica; then
                    ROLE="replica"
                    FAIL_COUNT=0
                else
                    log "PERINGATAN: Gagal menyambungkan ulang VPS 3 sebagai replika VPS 2!"
                fi
            else
                log "Timeout menunggu VPS 2 mengambil alih primary. Membuka kembali akses tulis di VPS 3..."
                mysql -e "SET GLOBAL super_read_only = OFF; SET GLOBAL read_only = OFF;"
                redis_cmd DEL makanyuk:ha:failback_stage makanyuk:ha:server3_final_gtid >/dev/null || true
            fi
        fi
        sleep 1
    fi
done
