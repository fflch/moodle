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

// SMTP (no ambiente dev aponta para o mailpit, sem autenticação).
if ($env('MOODLE_SMTP_HOST')) {
    $CFG->smtphosts = $env('MOODLE_SMTP_HOST');
    $CFG->noreplyaddress = $env('MOODLE_NOREPLY', 'noreply@localhost');
    if ($env('MOODLE_SMTP_USER')) {
        $CFG->smtpuser   = $env('MOODLE_SMTP_USER');
        $CFG->smtppass   = $env('MOODLE_SMTP_PASS', '');
        $CFG->smtpsecure = $env('MOODLE_SMTP_SECURE', 'tls');
    }
}

// MOODLE_NOEMAILEVER=1 desativa todo envio de e-mail (o Moodle só registra
// no log, quando o debug está ligado, o que teria enviado).
if ($env('MOODLE_NOEMAILEVER')) {
    $CFG->noemailever = true;
}

// Sessões no redis (produção, com mais de uma réplica do app).
if ($env('MOODLE_REDIS_HOST')) {
    $CFG->session_handler_class = '\core\session\redis';
    $CFG->session_redis_host = $env('MOODLE_REDIS_HOST');
    $CFG->session_redis_port = (int) $env('MOODLE_REDIS_PORT', 6379);
    $CFG->session_redis_prefix = 'moodle_sess_';
    $CFG->session_redis_acquire_lock_timeout = 120;
    $CFG->session_redis_lock_expire = 7200;
}

// Arquivos (filedir) num bucket S3 privado (Garage) via tool_objectfs.
// Endpoint por IP: o SDK da AWS usa path-style sozinho (o Garage exige).
// Cache, temp, sessões etc. continuam no dataroot local.
if ($env('MOODLE_S3_BUCKET')) {
    $CFG->alternative_file_system_class = '\tool_objectfs\s3_file_system';
    $CFG->forced_plugin_settings['tool_objectfs'] = [
        'filesystem'          => '\tool_objectfs\s3_file_system',
        's3_key'              => $env('MOODLE_S3_KEY'),
        's3_secret'           => $env('MOODLE_S3_SECRET'),
        's3_bucket'           => $env('MOODLE_S3_BUCKET'),
        's3_region'           => $env('MOODLE_S3_REGION', 'garage'),
        's3_base_url'         => $env('MOODLE_S3_ENDPOINT'),
        'enabletasks'         => 1,
        'sizethreshold'       => 0,       // envia arquivos de qualquer tamanho
        'minimumage'          => 0,       // envia sem esperar (padrão: 7 dias)
        'deletelocal'         => 1,       // apaga a cópia local depois de enviada
        'consistencydelay'    => 600,
        'enablepresignedurls' => 0,       // o Garage é interno: tudo passa pelo Moodle
    ];
}

// Modo debug para desenvolvimento.
if ($env('MOODLE_DEBUG')) {
    $CFG->debug = E_ALL;
    $CFG->debugdisplay = 1;
}
