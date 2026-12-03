<?php

declare(strict_types=1);

namespace App\Enums;

enum TranscriptStatus: string
{
    case Processing = 'processing';
    case Draft = 'draft';
    case Corrected = 'corrected';
    case Verified = 'verified';
    case Failed = 'failed';
}
