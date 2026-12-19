ARG PHP_VERSION=8.4
FROM uspdev/uspdev-php-apache:${PHP_VERSION}

# A imagem base já traz composer, git, unzip, freetds/pdo_dblib (replicado USP),
# gd, intl, mysqli, pdo_mysql, soap, zip, mbstring, bcmath, opcache, sodium,
# redis, memcached, rewrite e ServerName. Aqui só o que falta para o Moodle.
RUN apt-get update && apt-get install -y --no-install-recommends \
    libxslt1-dev \
    locales \
    mariadb-client \
    && docker-php-ext-install -j"$(nproc)" exif xsl \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

# locales usados pelos pacotes de idioma do Moodle (en -> en_AU, pt_br -> pt_BR)
RUN sed -i -E 's/^# *(en_AU\.UTF-8|en_US\.UTF-8|pt_BR\.UTF-8)/\1/' /etc/locale.gen \
    && locale-gen

ENV COMPOSER_ALLOW_SUPERUSER=1
ENV COMPOSER_MEMORY_LIMIT=-1
ENV COMPOSER_HOME=/tmp/composer
RUN git config --system --add safe.directory '*'

# moosh
RUN git clone --depth 1 https://github.com/tmuras/moosh.git /opt/moosh \
    && cd /opt/moosh \
    && composer install --no-dev --prefer-dist --no-interaction --no-progress --optimize-autoloader \
    && ln -s /opt/moosh/moosh.php /usr/local/bin/moosh

# php.ini (memory_limit/upload/post_max_size já vêm da base via PHP_MEMORY_LIMIT/PHP_UPLOAD_LIMIT)
RUN echo 'max_input_vars=5000' > "${PHP_INI_DIR}/conf.d/moodle.ini" \
    && { \
        echo 'opcache.enable=1'; \
        echo 'opcache.memory_consumption=256'; \
        echo 'opcache.max_accelerated_files=20000'; \
        echo 'opcache.revalidate_freq=0'; \
    } > "${PHP_INI_DIR}/conf.d/opcache.ini"

# apache: a partir do Moodle 5.1 o web root é moodle/public e
# rotas desconhecidas devem cair no roteador /r.php
RUN sed -i 's|/var/www/html|/var/www/html/moodle/public|' /etc/apache2/sites-available/000-default.conf \
    && { \
        echo '<Directory /var/www/html/moodle/public>'; \
        echo '    AllowOverride None'; \
        echo '    Require all granted'; \
        echo '    FallbackResource /r.php'; \
        echo '</Directory>'; \
    } > /etc/apache2/conf-available/moodle.conf \
    && a2enconf moodle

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
