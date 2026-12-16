<?php

declare(strict_types=1);

namespace App\Enums;

enum ProcessingStage: string
{
    case Probe = 'probe';
    case Thumbnail = 'thumbnail';
    case AudioExtraction = 'audio_extraction';
    case AudioRenditions = 'audio_renditions';
    case VideoRenditions = 'video_renditions';
    case HlsPackaging = 'hls_packaging';
    case PreviewGif = 'preview_gif';
    case MetadataExtraction = 'metadata_extraction';
    case Transcription = 'transcription';
}
