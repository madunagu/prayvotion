<?php

declare(strict_types=1);

namespace App\Domain\Media\Services;

/**
 * Chooses random segment start offsets for preview GIFs. Deterministic per
 * media id (seeded RNG) so retries/regeneration pick the same segments.
 */
final class PreviewGifSegments
{
    public const SEGMENT_MS = 600;

    public const FPS = 10;

    /** @return list<int> */
    public static function startsFor(int $durationMs, string $seed): array
    {
        if ($durationMs <= 3000) {
            return [0];
        }

        $usable = max(0, $durationMs - self::SEGMENT_MS);
        $count = min(5, max(2, intdiv($durationMs, 8000) + 1));

        mt_srand(crc32($seed));
        $starts = [];
        $guard = 0;
        while (count($starts) < $count && $guard++ < 100) {
            $start = mt_rand(0, $usable);
            if (! in_array($start, $starts, true)) {
                $starts[] = $start;
            }
        }
        mt_srand();
        sort($starts);

        return $starts;
    }

    public static function heightForWidth(int $width, ?int $sourceWidth, ?int $sourceHeight): int
    {
        if ($sourceWidth !== null && $sourceWidth > 0 && $sourceHeight !== null) {
            return (int) round($width * $sourceHeight / $sourceWidth);
        }

        return 270;
    }
}
