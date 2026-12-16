<?php

declare(strict_types=1);

namespace App\Domain\Media\Contracts;

use App\Domain\Media\Services\ProbeResult;

/**
 * Renders an animated preview GIF from random segments of a video source.
 * Implementations: FfmpegPreviewGifGenerator (production/dev) and
 * FakePreviewGifGenerator (tests).
 */
interface PreviewGifGenerator
{
    /**
     * @param  list<int>  $segmentStartsMs  Sorted segment start offsets (ms).
     * @return array{width: int, height: int, fps: int, segments_ms: list<int>}
     */
    public function generate(
        string $sourcePath,
        string $destinationPath,
        ProbeResult $probe,
        array $segmentStartsMs,
    ): array;
}
