<?php

declare(strict_types=1);

namespace App\Domain\Media\Services;

use App\Domain\Media\Contracts\PreviewGifGenerator;
use Illuminate\Support\Facades\Process;
use RuntimeException;
use Throwable;

/**
 * Renders preview GIFs with ffmpeg: each random segment is trimmed, scaled
 * to 480px wide at 10fps, concatenated, then palette-encoded
 * (palettegen/paletteuse) for small, smooth loops.
 */
final class FfmpegPreviewGifGenerator implements PreviewGifGenerator
{
    public function generate(
        string $sourcePath,
        string $destinationPath,
        ProbeResult $probe,
        array $segmentStartsMs,
    ): array {
        $binary = (string) config('media.ffmpeg_path', 'ffmpeg');
        $width = 480;
        $height = PreviewGifSegments::heightForWidth($width, $probe->width, $probe->height);

        $filters = [];
        $labels = [];
        foreach ($segmentStartsMs as $index => $startMs) {
            $durationMs = min(
                PreviewGifSegments::SEGMENT_MS,
                max(100, $probe->durationMs - $startMs),
            );
            $filters[] = sprintf(
                '[0:v]trim=start=%.3f:duration=%.3f,setpts=PTS-STARTPTS,fps=%d,scale=%d:-1:flags=lanczos[v%d]',
                $startMs / 1000,
                $durationMs / 1000,
                PreviewGifSegments::FPS,
                $width,
                $index,
            );
            $labels[] = "[v{$index}]";
        }

        $combined = count($labels) > 1
            ? implode('', $labels).'concat=n='.count($labels).':v=1:a=0[c]'
            : '[v0]';

        if (count($labels) > 1) {
            $filters[] = $combined;
            $combined = '[c]';
        }

        $filters[] = "{$combined}split[a][b]";
        $filters[] = '[a]palettegen=stats_mode=diff[p]';
        $filters[] = '[b][p]paletteuse=dither=bayer:bayer_scale=3';

        $dir = dirname($destinationPath);
        if (! is_dir($dir)) {
            mkdir($dir, 0755, true);
        }

        try {
            $result = Process::timeout(180)->run([
                $binary,
                '-y',
                '-i', $sourcePath,
                '-filter_complex', implode(';', $filters),
                '-loop', '0',
                $destinationPath,
            ]);
        } catch (Throwable $exception) {
            throw new RuntimeException("ffmpeg unavailable: {$exception->getMessage()}");
        }

        if (! $result->successful() || ! is_file($destinationPath) || filesize($destinationPath) === 0) {
            throw new RuntimeException(
                'ffmpeg preview generation failed (exit '.$result->exitCode().')',
            );
        }

        return [
            'width' => $width,
            'height' => $height,
            'fps' => PreviewGifSegments::FPS,
            'segments_ms' => $segmentStartsMs,
        ];
    }
}
