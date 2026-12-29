<?php

declare(strict_types=1);

return [
    // ffmpeg/ffprobe binaries used by server-side media derivatives.
    // Production workers must install ffmpeg (e.g. apt-get install ffmpeg)
    // or point *_PATH at a static build. The local adapter + sync queue run
    // the same pipeline in-process for development.
    'ffmpeg_path' => env('FFMPEG_PATH', 'ffmpeg'),
    'ffprobe_path' => env('FFPROBE_PATH', 'ffprobe'),

    // 'ffmpeg' renders real GIF bytes; 'fake' records placeholder bytes (tests).
    'preview_gif_driver' => env('PREVIEW_GIF_DRIVER', 'ffmpeg'),

    // 'ffmpeg' probes real bytes; 'fake' is for unit tests that register
    // ProbeResults (those tests bind FakeFfprobeInspector directly).
    'probe_driver' => env('PROBE_DRIVER', 'ffmpeg'),

    // Transcription backend: 'whisper' (WHISPER_CMD CLI) or 'fake' (tests).
    'transcription_driver' => env('TRANSCRIPTION_DRIVER', 'whisper'),
    'whisper_cmd' => env('WHISPER_CMD'),
    'whisper_model' => env('WHISPER_MODEL', 'faster-whisper'),
    'whisper_model_version' => env('WHISPER_MODEL_VERSION', 'local'),
];
