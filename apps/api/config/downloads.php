<?php

declare(strict_types=1);

return [
    // Licensing must permit offline downloads before the endpoint is enabled.
    'offline_enabled' => env('DOWNLOADS_OFFLINE_ENABLED', true),
    'max_user_download_bytes' => (int) env('DOWNLOADS_MAX_BYTES', 20 * 1024 * 1024 * 1024),
    'url_ttl_seconds' => (int) env('DOWNLOADS_URL_TTL', 900),
];
