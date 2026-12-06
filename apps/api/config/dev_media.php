<?php

declare(strict_types=1);

return [
    // Development-only local media streaming. Never enable in production.
    'enabled' => env('DEV_MEDIA_ENABLED', false),
    // Directories scanned for audio files (server-side only; never client supplied).
    'audio_dirs' => array_values(array_filter([
        env('DEV_MEDIA_LEGACY_DIR'),
        env('DEV_MEDIA_DIR'),
    ])),
    // Directory scanned for same-stem .lrc files.
    'lrc_dirs' => array_values(array_filter([
        env('DEV_LRC_DIR'),
        env('DEV_MEDIA_DIR'),
    ])),
    'token' => env('DEV_MEDIA_TOKEN'),
    // Base URL the mobile emulator/web browser can reach (e.g. http://10.0.2.2:8000).
    'public_base' => env('DEV_MEDIA_PUBLIC_BASE', env('APP_URL', 'http://127.0.0.1:8000')),
];
