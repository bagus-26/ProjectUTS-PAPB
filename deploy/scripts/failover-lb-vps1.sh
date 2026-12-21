#!/usr/bin/env bash
set -euo pipefail

# Jalankan di VPS 1 setelah VPS 3 dipromosikan menjadi MySQL primary.
MASTER_UPSTREAM="${1:-/etc/nginx/makanyuk/backend-master-upstream.conf}"

if [[ $EUID -ne 0 ]]; then
    echo "Skrip ini harus dijalankan sebagai root." >&2
    exit 1
fi

if [[ ! -f "$MASTER_UPSTREAM" ]]; then
    echo "Konfigurasi upstream database tidak ditemukan: $MASTER_UPSTREAM" >&2
    exit 1
fi

if grep -Fxq 'server 10.0.167.43:80 max_fails=1 fail_timeout=15s;' "$MASTER_UPSTREAM"; then
    echo "Upstream backend master sudah mengarah ke VPS 3."
    exit 0
fi

if ! grep -Fxq 'server 10.0.167.56:80 max_fails=1 fail_timeout=15s;' "$MASTER_UPSTREAM"; then
    echo "Isi upstream tidak dikenal; tidak akan mengubah konfigurasi." >&2
    exit 1
fi

BACKUP="$MASTER_UPSTREAM.failover-$(date +%Y%m%d%H%M%S)"
cp -a "$MASTER_UPSTREAM" "$BACKUP"
TMP_FILE="$(mktemp "${MASTER_UPSTREAM}.XXXXXX")"
printf '%s\n' 'server 10.0.167.43:80 max_fails=1 fail_timeout=15s;' > "$TMP_FILE"
chmod --reference="$MASTER_UPSTREAM" "$TMP_FILE"
mv "$TMP_FILE" "$MASTER_UPSTREAM"

if ! nginx -t; then
    cp -a "$BACKUP" "$MASTER_UPSTREAM"
    echo "Konfigurasi tidak valid; upstream lama dipulihkan." >&2
    exit 1
fi

systemctl reload nginx

echo "Backend master LB sekarang mengarah ke VPS 3."
