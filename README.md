# Moodle (Composer) + VPL

Moodle 5.3.x instalado com Composer, do jeito que a documentação oficial
recomenda ([Composer support](https://moodledev.io/docs/guides/composer)).
O equivalente ao `composer create-project drupal/recommended-project` do Drupal é:

    composer create-project moodle/seed meu-moodle

Este repositório já é esse projeto, com o plugin
[VPL – Virtual Programming Lab](https://github.com/jcrodriguez-dis/moodle-mod_vpl) (`mod_vpl`) adicionado.

## Estrutura

    composer.json      # moodle/moodle + composer-installer + scaffold + mod_vpl
    composer.lock
    config.php         # config do Moodle, lida de variáveis de ambiente (MOODLE_*)
    moodle/            # gerado pelo composer (não versionado)
    moodle/public/     # web root (a partir do Moodle 5.1)
    moodle/public/mod/vpl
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

### VPL

O VPL não está no Packagist nem no repositório de pacotes do moodle.org, e as tags do GitHub
estão desatualizadas (a última é v4.4.0-RC2). Por isso ele está declarado como repositório
`package` no `composer.json`, apontando para um commit do `master`
(`release = 5.0.3` no `version.php`). Declarar o pacote assim também resolve outro problema: o
`composer.json` original do VPL não depende de `moodle/moodle`, então o Composer
poderia instalar o plugin antes do core, e o core apagaria a pasta.

Para atualizar o VPL, troque `version` e `source.reference` (hash do commit) no bloco `vpl` do
`composer.json`, ajuste a versão em `require` e rode:

    docker compose exec moodle composer update jcrodriguez-dis/moodle-mod_vpl

Para executar e avaliar código, o VPL precisa de um **servidor de execução**
([vpl-jail-system](https://vpl.dis.ulpgc.es/documentation/installation)), configurado em
*Administração do site → Plugins → Módulos de atividade → VPL → Execution servers*.
Esse servidor não faz parte deste compose.

### Outros plugins

Plugins que seguem o padrão do Moodle (`type: moodle-<tipo>`, nome `vendor/moodle-<tipo>_<nome>`):

    composer require vendor/moodle-block_exemplo

Plugins só disponíveis no git: declare como fizemos com o VPL (repositório `package`), ou como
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
| `MOODLE_DEBUG`        | (vazio)                 |

Monte um volume persistente em `/var/www/moodledata` e rode o cron
(`php /var/www/html/moodle/admin/cli/cron.php`) a cada minuto.
