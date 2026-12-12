<?php

declare(strict_types=1);

namespace App\Enums;

enum CommentReactionType: string
{
    case Like = 'like';
    case Love = 'love';
    case Pray = 'pray';
    case Amen = 'amen';
    case Fire = 'fire';

    /** @return list<string> */
    public static function values(): array
    {
        return array_column(self::cases(), 'value');
    }
}
