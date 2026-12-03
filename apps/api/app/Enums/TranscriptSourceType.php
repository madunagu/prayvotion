<?php

declare(strict_types=1);

namespace App\Enums;

enum TranscriptSourceType: string
{
    case Machine = 'machine';
    case Uploader = 'uploader';
    case Administrator = 'administrator';
    case Imported = 'imported';
}
