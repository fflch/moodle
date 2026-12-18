#!/bin/sh
set -e

# No ambiente dev o diretório do projeto é montado em /var/www/html e
# esconde o vendor/ e moodle/ da imagem: instala na primeira subida.
if [ ! -f /var/www/html/moodle/public/index.php ]; then
    echo "moodle/ não encontrado, rodando composer install..."
    composer install --no-interaction --working-dir=/var/www/html
fi

exec "$@"
