<?php

use Illuminate\Contracts\Console\Kernel;
use Illuminate\Support\Facades\DB;

require dirname(__DIR__).'/vendor/autoload.php';
$app = require dirname(__DIR__).'/bootstrap/app.php';
$app->make(Kernel::class)->bootstrap();

try {
    $db = DB::connection('mysql');
    $options = $db->getConfig('options');
    if (config('database.default') !== 'mysql'
        || empty($options[PDO::MYSQL_ATTR_SSL_CA])
        || ($options[PDO::MYSQL_ATTR_SSL_VERIFY_SERVER_CERT] ?? null) !== true
        || $db->selectOne('SELECT DATABASE() AS db_name')->db_name !== 'campusconnect_jaijai') {
        throw new RuntimeException('Invalid deployment target.');
    }
    $rows = $db->select('SELECT table_name AS name FROM information_schema.tables WHERE table_schema = DATABASE()');
    $tables = array_map(static fn ($row) => $row->name, $rows);
    if ($tables) {
        $known = ['migrations', 'users', 'sessions', 'password_reset_tokens', 'cache', 'cache_locks',
            'jobs', 'job_batches', 'failed_jobs', 'personal_access_tokens', 'announcements', 'events',
            'event_rsvps', 'schedules', 'notifications', 'chatbot_messages', 'students'];
        if (!in_array('migrations', $tables, true) || array_diff($tables, $known)) {
            fwrite(STDERR, "Unexpected existing schema. Check the target before running migrations.\n");
            exit(1);
        }
        $files = array_map(static fn ($file) => basename($file, '.php'), glob(__DIR__.'/../database/migrations/*.php'));
        if (array_diff($db->table('migrations')->pluck('migration')->all(), $files)) {
            fwrite(STDERR, "The migration history does not match this checkout.\n");
            exit(1);
        }
    }
    echo "Dedicated schema and TLS configuration checked.\n";
} catch (Throwable $error) {
    fwrite(STDERR, "Database check failed. Verify the new TiDB host, port, grants, TLS and database name. SQL/error code: ".(int) $error->getCode()."\n");
    exit(1);
}
