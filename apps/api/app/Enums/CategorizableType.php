<?php

declare(strict_types=1);

namespace App\Enums;

enum CategorizableType: string
{
    case Media = 'media';
    case Event = 'event';

    /** @return list<string> */
    public static function values(): array
    {
        return array_column(self::cases(), 'value');
    }
}
