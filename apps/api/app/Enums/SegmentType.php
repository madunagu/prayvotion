<?php

declare(strict_types=1);

namespace App\Enums;

enum SegmentType: string
{
    case Speech = 'speech';
    case SungLyric = 'sung_lyric';
    case Unknown = 'unknown';
}
