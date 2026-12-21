#!/usr/bin/env bash
set -euo pipefail

# Jalankan di VPS 1 setelah VPS 3 dipromosikan menjadi MySQL primary.
LB_CONFIG="${1:-/etc/nginx/sites-enabled/loadbalancer}"
VPS3_IP="${VPS3_IP:-10.0.167.43}"
LB_CONFIG="$(readlink -f "$LB_CONFIG")"

if [[ $EUID -ne 0 ]]; then
    echo "Skrip ini harus dijalankan sebagai root." >&2
    exit 1
fi

if [[ ! -f "$LB_CONFIG" ]]; then
    echo "Konfigurasi Nginx tidak ditemukan: $LB_CONFIG" >&2
    exit 1
fi

cp -a "$LB_CONFIG" "$LB_CONFIG.failover-$(date +%Y%m%d%H%M%S)"
awk -v ip="$VPS3_IP" '
    /^upstream backend_master[[:space:]]*\{/ { in_master=1 }
    in_master && /server 10\.0\.167\.56:80;/ {
        sub(/10\.0\.167\.56/, ip)
    }
    /^}/ && in_master { in_master=0 }
    { print }
' "$LB_CONFIG" > "$LB_CONFIG.tmp"
mv "$LB_CONFIG.tmp" "$LB_CONFIG"

nginx -t
systemctl reload nginx

curl -fsS --max-time 10 https://artandyo.cloud/up >/dev/null
echo "Backend master LB sekarang mengarah ke VPS 3 ($VPS3_IP)."
