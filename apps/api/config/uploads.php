<?php

declare(strict_types=1);

return [
    // Server-configured limits. Client claims are hints and are always re-verified.
    'max_file_size_bytes' => (int) env('UPLOAD_MAX_SIZE_BYTES', 2 * 1024 * 1024 * 1024),
    'part_size_bytes' => (int) env('UPLOAD_PART_SIZE_BYTES', 8 * 1024 * 1024),
    'session_ttl_minutes' => (int) env('UPLOAD_SESSION_TTL_MINUTES', 60),
    'max_concurrent_uploads' => (int) env('UPLOAD_MAX_CONCURRENT', 3),
    'max_user_pending_bytes' => (int) env('UPLOAD_MAX_PENDING_BYTES', 6 * 1024 * 1024 * 1024),
    'presigned_url_ttl_seconds' => (int) env('UPLOAD_PRESIGN_TTL', 600),
    'max_parts_per_batch' => (int) env('UPLOAD_MAX_PARTS_PER_BATCH', 20),

    'allowed_mime_types' => [
        'audio/mpeg',
        'audio/mp4',
        'audio/x-m4a',
        'audio/wav',
        'audio/x-wav',
        'audio/flac',
        'audio/ogg',
        'video/mp4',
        'video/quicktime',
        'video/x-m4v',
    ],

    // 's3' uses presigned multipart URLs (production); 'local' is for tests/dev.
    'storage_adapter' => env('UPLOAD_STORAGE_ADAPTER', 's3'),
    'private_disk' => env('UPLOAD_PRIVATE_DISK', 'local'),
];
