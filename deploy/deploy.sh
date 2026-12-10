#!/usr/bin/env bash
# Deploy di satu VPS app. Pemakaian: bash deploy/deploy.sh /var/www/makanyuk [--migrate]
# CI mengirim SKIP_PULL=1 setelah reset ke commit yang sudah diuji.
set -euo pipefail

DIR="${1:?Alamat folder proyek wajib diisi}"
MIGRATE="${2:-}"
BRANCH="${DEPLOY_BRANCH:-development}"
# Repo root berisi backend/; CI memanggil dengan /var/www/makanyuk.
[ -f "$DIR/backend/artisan" ] && DIR="$DIR/backend"
cd "$DIR"
export COMPOSER_ALLOW_SUPERUSER=1

if [ "${SKIP_PULL:-0}" != "1" ]; then
    git pull --ff-only origin "$BRANCH"
fi

php artisan down --retry=30 || true
trap 'php artisan up' EXIT

composer install --no-dev --prefer-dist --no-interaction --optimize-autoloader
php artisan optimize:clear
php artisan storage:link || true

if [ "$MIGRATE" = "--migrate" ]; then
    php artisan migrate --force
fi

php artisan config:cache
php artisan route:cache
php artisan view:cache
php artisan queue:restart

chown -R www-data:www-data storage bootstrap/cache

# Nama service beda per distro: php8.3-fpm / php-fpm.
sudo systemctl reload php8.3-fpm 2>/dev/null || sudo systemctl reload php-fpm
