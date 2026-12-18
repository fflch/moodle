<?php
// Configuração do Moodle para instalação via Composer (moodle/seed).
// Os valores vêm de variáveis de ambiente (docker compose / produção).
// Não inclua lib/setup.php aqui: o shim gerado em moodle/config.php
// carrega este arquivo e depois o setup.

unset($CFG);
global $CFG;
$CFG = new stdClass();

$env = static fn(string $name, $default = null) => getenv($name) !== false ? getenv($name) : $default;

$CFG->dbtype    = $env('MOODLE_DB_TYPE', 'mariadb');
$CFG->dblibrary = 'native';
$CFG->dbhost    = $env('MOODLE_DB_HOST', 'mariadb');
$CFG->dbname    = $env('MOODLE_DB_NAME', 'moodle');
$CFG->dbuser    = $env('MOODLE_DB_USER', 'moodle');
$CFG->dbpass    = $env('MOODLE_DB_PASS', 'moodle');
$CFG->prefix    = $env('MOODLE_DB_PREFIX', 'mdl_');
$CFG->dboptions = [
    'dbpersist' => 0,
    'dbport'    => $env('MOODLE_DB_PORT', ''),
    'dbsocket'  => '',
    'dbcollation' => 'utf8mb4_unicode_ci',
];

$CFG->wwwroot  = $env('MOODLE_WWWROOT', 'http://localhost:8000');
$CFG->dataroot = $env('MOODLE_DATAROOT', '/var/www/moodledata');
$CFG->admin    = 'admin';
$CFG->directorypermissions = 02777;

// O Apache já encaminha rotas desconhecidas para /r.php (FallbackResource).
$CFG->routerconfigured = true;

// Atrás de proxy reverso com HTTPS (ex.: traefik) defina MOODLE_SSLPROXY=1.
if ($env('MOODLE_SSLPROXY')) {
    $CFG->sslproxy = true;
}
if ($env('MOODLE_REVERSEPROXY')) {
    $CFG->reverseproxy = true;
}

// SMTP (no ambiente dev aponta para o mailpit).
if ($env('MOODLE_SMTP_HOST')) {
    $CFG->smtphosts = $env('MOODLE_SMTP_HOST');
    $CFG->noreplyaddress = $env('MOODLE_NOREPLY', 'noreply@localhost');
}

// Modo debug para desenvolvimento.
if ($env('MOODLE_DEBUG')) {
    $CFG->debug = E_ALL;
    $CFG->debugdisplay = 1;
}
