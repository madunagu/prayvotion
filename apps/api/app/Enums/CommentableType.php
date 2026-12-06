<?php

declare(strict_types=1);

namespace App\Enums;

use App\Models\Devotional;
use App\Models\Event;
use App\Models\Media;
use App\Models\WrittenPost;

enum CommentableType: string
{
    case Media = 'media';
    case Post = 'post';
    case Devotional = 'devotional';
    case Event = 'event';

    /** @return list<string> */
    public static function values(): array
    {
        return array_column(self::cases(), 'value');
    }

    /** @return class-string */
    public function modelClass(): string
    {
        return match ($this) {
            self::Media => Media::class,
            self::Post => WrittenPost::class,
            self::Devotional => Devotional::class,
            self::Event => Event::class,
        };
    }
}
