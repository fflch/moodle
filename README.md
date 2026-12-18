# Moodle (Composer)

Moodle 5.3.x instalado com Composer, do jeito que a documentação oficial
recomenda ([Composer support](https://moodledev.io/docs/guides/composer)).
O equivalente ao `composer create-project drupal/recommended-project` do Drupal é:

    composer create-project moodle/seed meu-moodle

Este repositório já é esse projeto.

## Estrutura

    composer.json      # moodle/moodle + composer-installer + scaffold
    composer.lock
    config.php         # config do Moodle, lida de variáveis de ambiente (MOODLE_*)
    moodle/            # gerado pelo composer (não versionado)
    moodle/public/     # web root (a partir do Moodle 5.1)
    vendor/            # gerado pelo composer (não versionado)
    msh                # atalho gerado para moodle/bin/moodle

- O `config.php` fica na raiz do projeto. O `moodle/config.php` é um shim gerado
  pelo `moodle/moodle-composer-scaffold`: ele inclui o `../config.php` e depois o `lib/setup.php`.
  Por isso **não** coloque `require_once(... 'lib/setup.php')` no `config.php` da raiz.
- O Apache aponta para `moodle/public` e usa `FallbackResource /r.php` (roteador do Moodle).
- `"extra": {"haspublicdir": true}` faz o `moodle/composer-installer` instalar os plugins em
  `moodle/public/<tipo>/<nome>`. Sem isso, numa instalação limpa ele usaria `moodle/<tipo>/<nome>`.
- `config.platform.php = 8.3.0` mantém o `composer.lock` compatível com o PHP 8.3 da imagem,
  mesmo que você rode o `composer` na sua máquina com PHP 8.4+.

## Ambiente dev

    docker compose up -d --build

Na primeira subida, o container roda `composer install` (o diretório do projeto é montado em
`/var/www/html` e esconde o `vendor/` e o `moodle/` que já vêm na imagem). Acompanhe com:

    docker compose logs -f moodle

Instalação do banco:

    docker compose exec moodle php moodle/admin/cli/install_database.php --agree-license \
        --adminuser=admin --adminpass='Admin123!' --adminemail=admin@localhost.local \
        --fullname="Moodle Dev" --shortname=moodle

Serviços:

| Serviço          | URL                          | Observação                     |
|------------------|------------------------------|--------------------------------|
| Moodle           | http://localhost:8000        | admin / Admin123!              |
| phpMyAdmin       | http://localhost:8081        |                                |
| Mailpit          | http://localhost:8025        | todos os e-mails do Moodle     |
| senhaunica-faker | http://auth.local:3141       | `127.0.0.1 auth.local` no /etc/hosts |
| cron             | container `moodle_cron`      | `admin/cli/cron.php` a cada 60s |

Comandos úteis:

    docker compose exec moodle php moodle/admin/cli/upgrade.php --non-interactive
    docker compose exec moodle php moodle/admin/cli/purge_caches.php
    docker compose exec moodle ./msh            # console do Moodle (bin/moodle)
    docker compose exec moodle moosh -p moodle/public plugin-list

Recomeçar do zero:

    docker compose down -v && rm -rf vendor moodle msh

## Atualizar o Moodle / plugins

    docker compose exec moodle composer update moodle/moodle
    docker compose exec moodle php moodle/admin/cli/upgrade.php --non-interactive

O `composer.json` aceita `^5.3`. Para mudar de versão maior, edite a restrição, por exemplo `"moodle/moodle": "^5.4"`.

### Plugins

Plugins que seguem o padrão do Moodle (`type: moodle-<tipo>`, nome `vendor/moodle-<tipo>_<nome>`):

    composer require vendor/moodle-block_exemplo

Plugins só disponíveis no git: declare um repositório `package` no `composer.json` (com
`type: moodle-<tipo>` e `require` de `moodle/moodle`, para o core ser instalado antes), ou um
repositório `vcs` se o `composer.json` deles já depender de `moodle/moodle`.

## Imagem Docker (produção)

O workflow `.github/workflows/docker.yml` gera e publica a imagem no GHCR a cada tag:

    git tag 1.0.0 && git push origin 1.0.0
    # -> ghcr.io/<owner>/<repo>:1.0.0

A imagem já traz o Moodle e os plugins instalados (`composer install --no-dev`). Configure
com variáveis de ambiente:

| Variável              | Padrão                  |
|-----------------------|-------------------------|
| `MOODLE_WWWROOT`      | `http://localhost:8000` |
| `MOODLE_DATAROOT`     | `/var/www/moodledata`   |
| `MOODLE_DB_TYPE`      | `mariadb`               |
| `MOODLE_DB_HOST`      | `mariadb`               |
| `MOODLE_DB_PORT`      | (vazio)                 |
| `MOODLE_DB_NAME`      | `moodle`                |
| `MOODLE_DB_USER`      | `moodle`                |
| `MOODLE_DB_PASS`      | `moodle`                |
| `MOODLE_DB_PREFIX`    | `mdl_`                  |
| `MOODLE_SSLPROXY`     | (vazio) `1` atrás de proxy HTTPS (traefik) |
| `MOODLE_REVERSEPROXY` | (vazio)                 |
| `MOODLE_SMTP_HOST`    | (vazio), ex.: `smtp:25` |
| `MOODLE_NOREPLY`      | `noreply@localhost`     |
| `MOODLE_SMTP_USER`    | (vazio): sem autenticação SMTP |
| `MOODLE_SMTP_PASS`    | (vazio)                 |
| `MOODLE_SMTP_SECURE`  | `tls`                   |
| `MOODLE_REDIS_HOST`   | (vazio): sessões no banco/disco; com valor, sessões no redis |
| `MOODLE_REDIS_PORT`   | `6379`                  |
| `MOODLE_S3_BUCKET`    | (vazio): arquivos no disco; com valor, arquivos no S3 (tool_objectfs) |
| `MOODLE_S3_KEY`       | (vazio)                 |
| `MOODLE_S3_SECRET`    | (vazio)                 |
| `MOODLE_S3_ENDPOINT`  | (vazio), ex.: `http://10.2.0.109:3900` (Garage) |
| `MOODLE_S3_REGION`    | `garage`                |
| `MOODLE_DEBUG`        | (vazio)                 |

Monte um volume persistente em `/var/www/moodledata` e rode o cron
(`php /var/www/html/moodle/admin/cli/cron.php`) a cada minuto.

### Arquivos no S3 (Garage)

Com `MOODLE_S3_BUCKET` definido, o [tool_objectfs](https://github.com/catalyst/moodle-tool_objectfs)
guarda os arquivos do Moodle (o `filedir`) num bucket **privado**: todo download passa pelo
`pluginfile.php`, que confere as permissões. Cache, temp e sessões continuam no dataroot.
Arquivos novos ficam primeiro no disco; a tarefa agendada do objectfs (cron) envia para o
bucket e apaga a cópia local depois de 10 minutos (`consistencydelay`).

Use o endpoint por **IP** (ex.: `http://10.2.0.109:3900`): assim o SDK da AWS usa
endereços path-style (`http://ip:porta/bucket/chave`), que é o que o Garage aceita. Com nome
de domínio ele usaria `bucket.dominio`, e o Garage precisaria de `root_domain` e DNS curinga.

A stack de produção fica no repositório `fflch/traefik` (`stacks/moodle.yml`).
