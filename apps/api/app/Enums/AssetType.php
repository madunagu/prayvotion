<?php

declare(strict_types=1);

namespace App\Enums;

enum AssetType: string
{
    case Original = 'original';
    case AudioRendition = 'audio_rendition';
    case VideoRendition = 'video_rendition';
    case Thumbnail = 'thumbnail';
    case PreviewGif = 'preview_gif';
    case Waveform = 'waveform';
    case Subtitle = 'subtitle';
    case Manifest = 'manifest';
    case TranscriptionSource = 'transcription_source';
}
