#!/usr/bin/env bash
set -euo pipefail

SOURCE_CONFIG="${1:?Path konfigurasi LB baru wajib diisi}"
LB_CONFIG="${LB_CONFIG:-/etc/nginx/sites-enabled/loadbalancer}"
MASTER_UPSTREAM="/etc/nginx/makanyuk/backend-master-upstream.conf"

if [[ $EUID -ne 0 ]]; then
    echo "Skrip ini harus dijalankan sebagai root." >&2
    exit 1
fi

if [[ ! -f "$SOURCE_CONFIG" ]]; then
    echo "File konfigurasi sumber tidak ditemukan: $SOURCE_CONFIG" >&2
    exit 1
fi

LB_CONFIG="$(readlink -f "$LB_CONFIG")"
if [[ ! -f "$LB_CONFIG" ]]; then
    echo "Konfigurasi LB aktif tidak ditemukan: $LB_CONFIG" >&2
    exit 1
fi

mkdir -p "$(dirname "$MASTER_UPSTREAM")"
if [[ ! -f "$MASTER_UPSTREAM" ]]; then
    printf '%s\n' 'server 10.0.167.56:80 max_fails=1 fail_timeout=15s;' > "$MASTER_UPSTREAM"
    chmod 0644 "$MASTER_UPSTREAM"
fi

BACKUP="$LB_CONFIG.deploy-$(date +%Y%m%d%H%M%S)"
cp -a "$LB_CONFIG" "$BACKUP"
install -m 0644 "$SOURCE_CONFIG" "$LB_CONFIG"

if ! nginx -t; then
    cp -a "$BACKUP" "$LB_CONFIG"
    echo "Konfigurasi LB tidak valid; file sebelumnya dipulihkan." >&2
    exit 1
fi

systemctl reload nginx
echo "Konfigurasi load balancer berhasil diperbarui; status upstream master dipertahankan."
