FROM php:8.4-fpm-alpine
RUN docker-php-ext-install pdo_pgsql
WORKDIR /app
COPY src/Security/TrustedSessionIssuer.php src/Security/LoginThrottle.php src/Security/AuthSecurityEvents.php src/Security/IssuerAuthenticationService.php /app/src/Security/
COPY issuer/public/index.php /app/issuer/public/index.php
USER www-data
EXPOSE 9000
