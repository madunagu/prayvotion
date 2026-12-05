<?php

declare(strict_types=1);

return [
    // Development-only local media streaming. Never enable in production.
    'enabled' => env('DEV_MEDIA_ENABLED', false),
    'path' => env('DEV_MEDIA_PATH'),
    'token' => env('DEV_MEDIA_TOKEN'),
    // Base URL the mobile emulator/web browser can reach (e.g. http://10.0.2.2:8000).
    'public_base' => env('DEV_MEDIA_PUBLIC_BASE', env('APP_URL', 'http://127.0.0.1:8000')),

    // Dev-only LRC source used to seed the sample transcript.
    'lrc_path' => env('DEV_LRC_PATH'),
];
