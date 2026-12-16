<?php

declare(strict_types=1);

return [
    // ffmpeg binary used by server-side media derivatives (preview GIFs).
    // Production workers must install ffmpeg (e.g. apt-get install ffmpeg)
    // or point FFMPEG_PATH at a static build.
    'ffmpeg_path' => env('FFMPEG_PATH', 'ffmpeg'),

    // 'ffmpeg' renders real GIF bytes; 'fake' records placeholder bytes (tests).
    'preview_gif_driver' => env('PREVIEW_GIF_DRIVER', 'ffmpeg'),
];
