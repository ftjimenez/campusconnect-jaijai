<?php

$origin = rtrim(trim((string) env('FRONTEND_URL', '')), '/');
$local = in_array(env('APP_ENV'), ['local', 'testing'], true);

return [
    'paths' => ['api/*'],
    'allowed_methods' => ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
    'allowed_origins' => $local ? ['*'] : (preg_match('#^https://[a-z0-9.-]+$#iD', $origin) ? [$origin] : []),
    'allowed_origins_patterns' => [],
    'allowed_headers' => ['Accept', 'Authorization', 'Content-Type', 'X-Requested-With'],
    'exposed_headers' => [],
    'max_age' => 600,
    'supports_credentials' => false,
];
