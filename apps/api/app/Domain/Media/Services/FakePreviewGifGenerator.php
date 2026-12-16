<?php

declare(strict_types=1);

namespace App\Domain\Media\Services;

use App\Domain\Media\Contracts\PreviewGifGenerator;

/**
 * Test double: writes a minimal valid 1x1 GIF so storage/asset wiring can be
 * exercised without ffmpeg. Never bound in production unless configured.
 */
final class FakePreviewGifGenerator implements PreviewGifGenerator
{
    private const TINY_GIF_BASE64 = 'R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==';

    public function generate(
        string $sourcePath,
        string $destinationPath,
        ProbeResult $probe,
        array $segmentStartsMs,
    ): array {
        $dir = dirname($destinationPath);
        if (! is_dir($dir)) {
            mkdir($dir, 0755, true);
        }
        file_put_contents($destinationPath, base64_decode(self::TINY_GIF_BASE64));

        return [
            'width' => 480,
            'height' => PreviewGifSegments::heightForWidth(480, $probe->width, $probe->height),
            'fps' => PreviewGifSegments::FPS,
            'segments_ms' => $segmentStartsMs,
        ];
    }
}
