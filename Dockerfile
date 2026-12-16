FROM php:8.3-apache-bookworm
COPY --from=composer:2 /usr/bin/composer /usr/local/bin/composer
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates unzip \
    && docker-php-ext-install -j2 pdo_mysql opcache \
    && a2enmod rewrite \
    && cp "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini" \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /var/www/html
COPY deploy/apache.conf /etc/apache2/sites-available/000-default.conf
COPY composer.json composer.lock ./
RUN COMPOSER_ALLOW_SUPERUSER=1 composer install --no-interaction --prefer-dist \
    --no-dev --no-scripts --no-autoloader --no-progress
COPY . .
RUN mkdir -p bootstrap/cache database/factories database/seeders storage/app/private storage/app/public storage/logs \
        storage/framework/cache/data storage/framework/sessions storage/framework/views \
    && COMPOSER_ALLOW_SUPERUSER=1 composer dump-autoload --no-dev --optimize --no-scripts \
    && composer check-platform-reqs --no-dev \
    && find app bootstrap config database/migrations routes deploy -name '*.php' -print0 | xargs -0 -n1 php -l \
    && APP_ENV=testing DB_CONNECTION=sqlite DB_DATABASE=:memory: DB_URL= php artisan migrate --force --no-interaction \
    && APP_ENV=testing php artisan route:list --path=api/v1 --except-vendor \
    && chown -R www-data:www-data storage bootstrap/cache
ENV PORT=10000
EXPOSE 10000
CMD ["sh", "deploy/start.sh"]
