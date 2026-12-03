<?php

declare(strict_types=1);

namespace App\Domain\Catalogue;

use App\Models\Album;
use App\Models\Artist;
use App\Models\Event;
use App\Models\Genre;
use App\Models\Location;
use App\Models\Organisation;
use App\Models\Venue;
use InvalidArgumentException;

final class CatalogueTypes
{
    /** @var array<string, class-string> */
    public const MAP = [
        'artists' => Artist::class,
        'organisations' => Organisation::class,
        'events' => Event::class,
        'venues' => Venue::class,
        'locations' => Location::class,
        'albums' => Album::class,
        'genres' => Genre::class,
    ];

    /** @return list<string> */
    public static function all(): array
    {
        return array_keys(self::MAP);
    }

    /** @return class-string */
    public static function model(string $type): string
    {
        if (! isset(self::MAP[$type])) {
            throw new InvalidArgumentException("Unknown catalogue type: {$type}");
        }

        return self::MAP[$type];
    }
}
