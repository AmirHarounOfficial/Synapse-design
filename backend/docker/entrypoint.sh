#!/usr/bin/env sh
set -e

cd /var/www/html

# Ensure a .env exists and has an app key (the repo ships one; this is a safety net).
[ -f .env ] || cp .env.example .env
if ! grep -q "^APP_KEY=base64" .env; then
  php artisan key:generate --force --no-interaction
fi

# Upsert KEY=VALUE into .env. In this Laravel version the .env file overrides
# process env, so we must write the container's DB settings into .env directly.
set_env() {
  key="$1"
  val="$2"
  if grep -q "^${key}=" .env; then
    sed -i "s|^${key}=.*|${key}=${val}|" .env
  else
    echo "${key}=${val}" >> .env
  fi
}

set_env APP_ENV "${APP_ENV:-local}"
set_env APP_DEBUG "${APP_DEBUG:-false}"
set_env LOG_LEVEL "${LOG_LEVEL:-warning}"
set_env APP_URL "${APP_URL:-https://jo.schookeep.com}"
set_env APP_TIMEZONE "${APP_TIMEZONE:-Asia/Amman}"
# A fixed key from the environment survives rebuilds of the image.
[ -n "${APP_KEY:-}" ] && set_env APP_KEY "${APP_KEY}"
[ -n "${OPENROUTER_API_KEY:-}" ] && set_env OPENROUTER_API_KEY "${OPENROUTER_API_KEY}"
set_env DB_CONNECTION "${DB_CONNECTION:-mysql}"
set_env DB_HOST "${DB_HOST:-db}"
set_env DB_PORT "${DB_PORT:-3306}"
set_env DB_DATABASE "${DB_DATABASE:-schookeep}"
set_env DB_USERNAME "${DB_USERNAME:-schookeep}"
set_env DB_PASSWORD "${DB_PASSWORD:-secret}"
set_env SESSION_DRIVER "${SESSION_DRIVER:-database}"
set_env CACHE_STORE "${CACHE_STORE:-database}"
set_env QUEUE_CONNECTION "${QUEUE_CONNECTION:-database}"

# Ensure storage/logs directory exists, laravel.log is created, and permissions are set
mkdir -p storage/logs
if [ ! -s storage/logs/laravel.log ]; then
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] local.INFO: SchooKeep API & Log Viewer initialized." > storage/logs/laravel.log
fi
chmod -R 777 storage bootstrap/cache

# Drop any stale caches so fresh .env and templates are used.
php artisan config:clear >/dev/null 2>&1 || true
php artisan view:clear >/dev/null 2>&1 || true

# Wait for the database to accept connections before migrating.
echo "Waiting for database ${DB_HOST}:${DB_PORT}..."
until php -r "exit((function(){try{new PDO('mysql:host='.getenv('DB_HOST').';port='.getenv('DB_PORT'), getenv('DB_USERNAME'), getenv('DB_PASSWORD')); return 0;}catch(Throwable \$e){return 1;}})());" 2>/dev/null; do
  sleep 2
done
echo "Database is up."

php artisan migrate --force --no-interaction
# Demo data only into an empty database: the demo seeder resets the demo
# accounts' passwords, so it must never run again once the school uses it.
if [ "${SEED_DEMO_DATA:-false}" = "true" ] && [ "$(php artisan tinker --execute='echo \App\Models\User::count();' 2>/dev/null | tail -n1)" = "0" ]; then
  php artisan db:seed --force --no-interaction
fi
php artisan config:cache >/dev/null 2>&1 || true
php artisan route:cache >/dev/null 2>&1 || true

# Public symlink so uploaded files (local 'public' disk) are served at /storage/...
php artisan storage:link >/dev/null 2>&1 || true

# Ensure Log Viewer assets, views, and config are published for container monitoring
php artisan vendor:publish --tag=log-viewer-assets --force >/dev/null 2>&1 || true
php artisan vendor:publish --tag=log-viewer-views --force >/dev/null 2>&1 || true
php artisan vendor:publish --tag=log-viewer-config --force >/dev/null 2>&1 || true

echo "Starting SchooKeep API on :8000"
exec php artisan serve --host=0.0.0.0 --port=8000 --no-reload
