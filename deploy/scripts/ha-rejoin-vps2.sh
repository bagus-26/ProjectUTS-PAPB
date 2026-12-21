#!/usr/bin/env bash
# Failback otomatis & aman di VPS 2 (Primary).
# Memastikan tidak ada split-brain saat VPS 2 menyala ulang setelah VPS 3
# dipromosikan menjadi primary.
#
# Pemakaian:
#   ha-rejoin-vps2.sh --once    (untuk systemd Before=nginx.service)
#   ha-rejoin-vps2.sh --daemon  (berjaga jika MySQL/Nginx di-stop/start tanpa reboot)
set -uo pipefail

MODE="${1:---daemon}"
ENV_APP="/var/www/makanyuk/backend/.env"
ENV_HA="/etc/makanyuk-ha.env"
LOCK_FILE="/run/makanyuk-ha-rejoin.lock"

if [ ! -f "$ENV_APP" ] || [ ! -f "$ENV_HA" ]; then
    echo "[ha-vps2] File konfigurasi $ENV_APP atau $ENV_HA tidak ditemukan." >&2
    exit 1
fi

# shellcheck disable=SC1090
source "$ENV_HA"

VPS2_IP="${VPS2_IP:-10.0.167.56}"
VPS3_IP="${VPS3_IP:-10.0.167.43}"
REPL_USER="${REPL_USER:-repl_ha}"
REPL_PASSWORD="${REPL_PASSWORD:-}"
DB_USER="${DB_USER:-makanyuk}"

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
    echo "[ha-vps2] $(date '+%Y-%m-%d %H:%M:%S') $*"
}

redis_cmd() {
    if [ -n "$REDIS_PASSWORD" ] && [ "$REDIS_PASSWORD" != "null" ]; then
        timeout 2 env REDISCLI_AUTH="$REDIS_PASSWORD" redis-cli -h "$REDIS_HOST" -p "$REDIS_PORT" --raw "$@" 2>/dev/null
    else
        timeout 2 redis-cli -h "$REDIS_HOST" -p "$REDIS_PORT" --raw "$@" 2>/dev/null
    fi
}

check_local_mysql() {
    timeout 2 mysql -NBe "SELECT 1" >/dev/null 2>&1
}

check_vps3_mysql() {
    timeout 2 mysql -h "$VPS3_IP" -u "$DB_USER" -p"$DB_PASSWORD" --connect-timeout=1 -NBe "SELECT 1" >/dev/null 2>&1
}

do_failback() {
    exec 9>"$LOCK_FILE"
    if ! flock -n 9; then
        return 0
    fi

    local primary_state
    primary_state="$(redis_cmd GET makanyuk:ha:primary || true)"

    if [ "$primary_state" != "server-3" ]; then
        return 0
    fi

    if ! check_local_mysql; then
        # MySQL lokal memang masih mati; jangan melakukan apa pun.
        return 0
    fi

    if ! check_vps3_mysql; then
        log "Redis menandai server-3 sebagai primary, tetapi MySQL VPS 3 ($VPS3_IP) tidak merespons. Menunggu..."
        return 1
    fi

    log "Memulai failback aman dari VPS 3 ($VPS3_IP) ke VPS 2..."

    # Tahan trafik di VPS 2 selama sinkronisasi agar VPS 1 tetap meneruskan 100% trafik ke VPS 3.
    systemctl stop nginx 2>/dev/null || true

    # Atur VPS 2 sebagai replika sementara untuk mengejar seluruh transaksi GTID dari VPS 3.
    mysql -e "
        SET GLOBAL super_read_only = ON;
        SET GLOBAL read_only = ON;
        STOP REPLICA;
        RESET REPLICA ALL;
        CHANGE REPLICATION SOURCE TO
            SOURCE_HOST='${VPS3_IP}',
            SOURCE_USER='${REPL_USER}',
            SOURCE_PASSWORD='${REPL_PASSWORD}',
            SOURCE_AUTO_POSITION=1,
            GET_SOURCE_PUBLIC_KEY=1;
        START REPLICA;
    "

    local synced=0
    for i in $(seq 1 30); do
        local status io sql sbm err
        status="$(mysql -e "SHOW REPLICA STATUS\G" 2>/dev/null || true)"
        io="$(echo "$status" | awk -F': ' '/Replica_IO_Running:/ {print $2}' | tr -d '[:space:]')"
        sql="$(echo "$status" | awk -F': ' '/Replica_SQL_Running:/ {print $2}' | tr -d '[:space:]')"
        sbm="$(echo "$status" | awk -F': ' '/Seconds_Behind_Source:/ {print $2}' | tr -d '[:space:]')"
        err="$(echo "$status" | awk -F': ' '/Last_SQL_Error:/ {print $2}')"

        if [ "$io" = "Yes" ] && [ "$sql" = "Yes" ] && [ "$sbm" = "0" ]; then
            synced=1
            log "Catch-up GTID awal selesai (${i}s, Seconds_Behind_Source=0)."
            break
        fi

        if [ -n "$err" ]; then
            log "GALAT replikasi saat catch-up dari VPS 3: ${err}. Failback dibatalkan (nginx tetap dihentikan demi mencegah split-brain)."
            return 1
        fi
        sleep 1
    done

    if [ "$synced" != "1" ]; then
        log "Timeout 30s menunggu catch-up GTID dari VPS 3. Failback dibatalkan (nginx tetap dihentikan)."
        return 1
    fi

    # Sinyal ke VPS 3 agar membekukan akses tulis sebentar dan mengirim FINAL_GTID.
    redis_cmd SET makanyuk:ha:failback_stage "vps2_caught_up" EX 45 >/dev/null || true

    local frozen=0
    for _ in $(seq 1 30); do
        local stage
        stage="$(redis_cmd GET makanyuk:ha:failback_stage || true)"
        if [ "$stage" = "vps3_frozen" ]; then
            frozen=1
            break
        fi
        sleep 0.5
    done

    if [ "$frozen" != "1" ]; then
        log "Timeout menunggu VPS 3 membekukan transaksi. Failback dibatalkan."
        redis_cmd DEL makanyuk:ha:failback_stage >/dev/null || true
        return 1
    fi

    local final_gtid
    final_gtid="$(redis_cmd GET makanyuk:ha:server3_final_gtid | tr -d '[:space:]')"
    if [ -n "$final_gtid" ]; then
        local waited
        waited="$(mysql -NBe "SELECT WAIT_FOR_EXECUTED_GTID_SET('${final_gtid}', 15);" 2>/dev/null || echo "1")"
        if [ "$waited" != "0" ]; then
            log "Timeout menunggu WAIT_FOR_EXECUTED_GTID_SET(${final_gtid}). Failback dibatalkan."
            return 1
        fi
        log "Seluruh transaksi VPS 3 (FINAL_GTID=${final_gtid}) telah diterapkan di VPS 2."
    fi

    # Promosikan VPS 2 kembali menjadi Primary.
    mysql -e "
        STOP REPLICA;
        RESET REPLICA ALL;
        SET GLOBAL super_read_only = OFF;
        SET GLOBAL read_only = OFF;
    "

    redis_cmd SET makanyuk:ha:primary "server-2" >/dev/null || true
    redis_cmd DEL makanyuk:ha:failback_stage makanyuk:ha:server3_final_gtid >/dev/null || true

    systemctl start nginx 2>/dev/null || true
    systemctl is-active --quiet php8.3-fpm || systemctl start php8.3-fpm 2>/dev/null || true
    systemctl is-active --quiet makanyuk-queue || systemctl start makanyuk-queue 2>/dev/null || true

    log "Failback selesai! VPS 2 kembali menjadi PRIMARY tanpa kehilangan data."
    return 0
}

if [ "$MODE" = "--once" ]; then
    do_failback
    exit $?
fi

log "Memulai daemon auto-failback VPS 2..."
while true; do
    do_failback || true
    sleep 3
done
