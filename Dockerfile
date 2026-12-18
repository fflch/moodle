FROM php:8.3-apache

# pacotes do sistema
RUN sed -i 's|main|main non-free|' /etc/apt/sources.list.d/debian.sources && apt-get update && apt-get install -y \
    unixodbc \
    unixodbc-dev \
    freetds-bin \
    freetds-dev \
    libicu-dev \
    git \
    unzip \
    libzip-dev \
    libonig-dev \
    libxml2-dev \
    libjpeg-dev \
    libpng-dev \
    libfreetype6-dev \
    libxslt1-dev \
    libcurl4-openssl-dev \
    mariadb-client \
    curl \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

# extensões php exigidas pelo Moodle (+ pdo_dblib para o replicado USP)
RUN docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install -j"$(nproc)" \
    gd \
    intl \
    mysqli \
    pdo_mysql \
    soap \
    zip \
    mbstring \
    bcmath \
    exif \
    opcache \
    pdo_dblib \
    xsl \
    curl

# composer
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer
ENV COMPOSER_ALLOW_SUPERUSER=1
ENV COMPOSER_MEMORY_LIMIT=-1
ENV COMPOSER_HOME=/tmp/composer
RUN git config --system --add safe.directory '*'

# moosh
RUN git clone --depth 1 https://github.com/tmuras/moosh.git /opt/moosh \
    && cd /opt/moosh \
    && composer install --no-dev --prefer-dist --no-interaction --no-progress --optimize-autoloader \
    && ln -s /opt/moosh/moosh.php /usr/local/bin/moosh

# php.ini
ENV PHP_MEMORY_LIMIT=512M
ENV PHP_UPLOAD_LIMIT=512M
RUN { \
        echo 'memory_limit=${PHP_MEMORY_LIMIT}'; \
        echo 'upload_max_filesize=${PHP_UPLOAD_LIMIT}'; \
        echo 'post_max_size=${PHP_UPLOAD_LIMIT}'; \
        echo 'max_input_vars=5000'; \
    } > "${PHP_INI_DIR}/conf.d/moodle.ini" \
    && { \
        echo 'opcache.enable=1'; \
        echo 'opcache.memory_consumption=256'; \
        echo 'opcache.max_accelerated_files=20000'; \
        echo 'opcache.revalidate_freq=0'; \
    } > "${PHP_INI_DIR}/conf.d/opcache.ini"

# apache: a partir do Moodle 5.1 o web root é moodle/public e
# rotas desconhecidas devem cair no roteador /r.php
RUN a2enmod rewrite \
    && sed -i 's|/var/www/html|/var/www/html/moodle/public|' /etc/apache2/sites-available/000-default.conf \
    && { \
        echo '<Directory /var/www/html/moodle/public>'; \
        echo '    AllowOverride None'; \
        echo '    Require all granted'; \
        echo '    FallbackResource /r.php'; \
        echo '</Directory>'; \
    } > /etc/apache2/conf-available/moodle.conf \
    && a2enconf moodle \
    && echo "ServerName localhost" >> /etc/apache2/apache2.conf

# moodledata
RUN mkdir -p /var/www/moodledata && chown www-data:www-data /var/www/moodledata && chmod 0777 /var/www/moodledata

# código: Moodle + plugins instalados via composer
WORKDIR /var/www/html
COPY composer.json composer.lock config.php ./
RUN composer install --no-dev --prefer-dist --no-interaction --no-progress --optimize-autoloader

COPY docker/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

EXPOSE 80
ENTRYPOINT ["entrypoint.sh"]
CMD ["apache2-foreground"]
