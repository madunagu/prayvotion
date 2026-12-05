<?php

declare(strict_types=1);

return [
    // Shared secret required via X-Metrics-Token. Leave empty in production to disable.
    'token' => env('METRICS_TOKEN'),
];
