FROM php:8.4-fpm-bookworm
RUN apt-get update \n    && apt-get install -y --no-install-recommends libpq-dev \n    && docker-php-ext-install pdo_pgsql \n    && rm -rf /var/lib/apt/lists/*
WORKDIR /var/www/html
