#!/bin/sh
set -eu
cd /var/www/html
: "${PORT:=10000}"
: "${APP_URL:=${RENDER_EXTERNAL_URL:-}}"
: "${APP_URL:?Missing public service URL}"
: "${DB_HOST:?Missing TiDB host}"
: "${DB_USERNAME:?Missing TiDB username}"
: "${DB_PASSWORD:?Missing TiDB password}"
: "${MYSQL_ATTR_SSL_CA:?Missing CA bundle}"
: "${LARAVEL_KEY_MATERIAL:?Missing persistent Render secret}"
case "$PORT" in ''|*[!0-9]*) echo "Invalid port" >&2; exit 1;; esac
if [ "${DB_DATABASE:-}" != campusconnect_jaijai ] || [ "${DB_CONNECTION:-}" != mysql ] \
   || [ -n "${DB_URL:-}" ] || [ -n "${DB_SOCKET:-}" ] || [ ! -r "$MYSQL_ATTR_SSL_CA" ]; then
    echo "Check the dedicated database name, MySQL connection, and CA bundle." >&2
    exit 1
fi
export PORT APP_URL
# Render keeps the same generated secret across deployments. Derive the 32-byte AES key.
APP_KEY="$(php -r 'echo "base64:",base64_encode(hash("sha256",getenv("LARAVEL_KEY_MATERIAL"),true));')"
export APP_KEY
unset LARAVEL_KEY_MATERIAL
printf 'Listen 0.0.0.0:%s\n' "$PORT" > /etc/apache2/ports.conf
apache2ctl configtest
php artisan package:discover --no-interaction
php deploy/check-database.php
php artisan migrate --force --no-interaction
php artisan config:cache --no-interaction
chown -R www-data:www-data storage bootstrap/cache
exec apache2-foreground
