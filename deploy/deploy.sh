#!/usr/bin/env bash
# Deploy di satu VPS app. Pemakaian: bash deploy/deploy.sh /var/www/makanyuk [--migrate]
set -euo pipefail

DIR="${1:?Alamat folder proyek wajib diisi}"
MIGRATE="${2:-}"
cd "$DIR"

php artisan down --retry=30 || true
trap 'php artisan up' EXIT

git pull --ff-only
composer install --no-dev --prefer-dist --no-interaction --optimize-autoloader
php artisan storage:link || true

if [ "$MIGRATE" = "--migrate" ]; then
    php artisan migrate --force
fi

php artisan config:cache
php artisan route:cache
php artisan view:cache
php artisan queue:restart

# Nama service beda per distro: php8.4-fpm / php-fpm.
sudo systemctl reload php8.4-fpm 2>/dev/null || sudo systemctl reload php-fpm
