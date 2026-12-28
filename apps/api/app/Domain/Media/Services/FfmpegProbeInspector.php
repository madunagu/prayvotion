<?php

declare(strict_types=1);

namespace App\Domain\Media\Services;

use App\Domain\Media\Contracts\FfprobeInspector;
use App\Domain\Uploads\Contracts\StorageAdapter;
use Illuminate\Support\Facades\Process;
use RuntimeException;
use Throwable;

/**
 * Real ffprobe-backed inspector. Downloads the private object to a temp
 * file (verification already happened at completion; we probe a local copy),
 * runs ffprobe with an argv array (never a shell string), and parses JSON.
 * Throws on any failure so the probe stage records a permanent failure.
 */
final class FfmpegProbeInspector implements FfprobeInspector
{
    public function __construct(
        private readonly StorageAdapter $storage,
        private readonly string $ffprobePath = 'ffprobe',
    ) {}

    public function inspect(string $objectKey): ProbeResult
    {
        $tmpDir = storage_path('app/tmp/probe/'.uniqid('', true));
        if (! is_dir($tmpDir)) {
            mkdir($tmpDir, 0755, true);
        }
        $localPath = $tmpDir.'/input';

        try {
            $this->storage->downloadToFile($objectKey, $localPath);

            try {
                $result = Process::timeout(300)->run([
                    $this->ffprobePath,
                    '-v', 'error',
                    '-show_format',
                    '-show_streams',
                    '-of', 'json',
                    $localPath,
                ]);
            } catch (Throwable $exception) {
                throw new RuntimeException('ffprobe unavailable: '.$exception->getMessage());
            }

            if (! $result->successful()) {
                // ffprobe binary missing/incompatible (e.g. only ffmpeg is
                // installed): fall back to parsing `ffmpeg -i` metadata.
                // Still trusted technical metadata from the file itself.
                return $this->probeViaFfmpeg($localPath);
            }

            $decoded = json_decode($result->output(), true);
            if (! is_array($decoded) || ! isset($decoded['format'], $decoded['streams'])) {
                throw new RuntimeException('ffprobe returned malformed JSON.');
            }

            $format = $decoded['format'];
            $durationSeconds = (float) ($format['duration'] ?? 0);
            $sizeBytes = (int) ($format['size'] ?? (is_file($localPath) ? filesize($localPath) : 0));

            $audioStreams = [];
            $videoStreams = [];
            $audioCodec = null;
            $sampleRate = null;
            $width = null;
            $height = null;
            $frameRate = null;
            $rotation = null;
            $tags = [];

            foreach ($decoded['streams'] as $stream) {
                if (! is_array($stream)) {
                    continue;
                }
                $type = $stream['codec_type'] ?? null;
                if ($type === 'audio') {
                    $codec = (string) ($stream['codec_name'] ?? '');
                    if ($codec !== '') {
                        $audioStreams[] = $codec;
                    }
                    $audioCodec ??= $codec !== '' ? $codec : null;
                    $sampleRate ??= isset($stream['sample_rate']) ? (int) $stream['sample_rate'] : null;
                } elseif ($type === 'video') {
                    $codec = (string) ($stream['codec_name'] ?? '');
                    if ($codec !== '') {
                        $videoStreams[] = $codec;
                    }
                    $width ??= isset($stream['width']) ? (int) $stream['width'] : null;
                    $height ??= isset($stream['height']) ? (int) $stream['height'] : null;
                    if (isset($stream['avg_frame_rate']) && is_string($stream['avg_frame_rate']) && str_contains($stream['avg_frame_rate'], '/')) {
                        [$num, $den] = explode('/', $stream['avg_frame_rate'], 2);
                        $frameRate ??= ((float) $den) > 0 ? round(((float) $num) / ((float) $den), 3) : null;
                    }
                    $sideData = $stream['side_data_list'] ?? [];
                    if (is_array($sideData)) {
                        foreach ($sideData as $side) {
                            if (is_array($side) && ($side['side_data_type'] ?? null) === 'Display Matrix' && isset($side['rotation'])) {
                                $rotation = (int) $side['rotation'];
                            }
                        }
                    }
                }
            }

            $rawTags = $format['tags'] ?? [];
            if (is_array($rawTags)) {
                foreach ($rawTags as $key => $value) {
                    $tags[mb_strtolower((string) $key)] = (string) $value;
                }
            }

            return new ProbeResult(
                format: (string) ($format['format_name'] ?? 'unknown'),
                durationMs: (int) round($durationSeconds * 1000),
                sizeBytes: $sizeBytes,
                audioStreams: $audioStreams,
                videoStreams: $videoStreams,
                streamCount: count($decoded['streams']),
                width: $width,
                height: $height,
                frameRate: $frameRate,
                rotation: $rotation,
                audioCodec: $audioCodec,
                sampleRate: $sampleRate,
                tags: $tags,
            );
        } finally {
            if (is_file($localPath)) {
                unlink($localPath);
            }
            if (is_dir($tmpDir)) {
                rmdir($tmpDir);
            }
        }
    }

    /**
     * Fallback probe via `ffmpeg -i` stderr parsing. Used only when ffprobe
     * is unavailable; extracts Duration, stream codecs/dimensions, and
     * metadata tags with the same none-fabricated rule as ffprobe (values
     * come from the file; unknown fields stay null/empty).
     */
    private function probeViaFfmpeg(string $localPath): ProbeResult
    {
        $ffmpeg = (string) config('media.ffmpeg_path', 'ffmpeg');
        try {
            $result = Process::timeout(120)->run([$ffmpeg, '-hide_banner', '-i', $localPath]);
        } catch (Throwable $exception) {
            throw new RuntimeException('ffmpeg probe fallback unavailable: '.$exception->getMessage());
        }
        $text = $result->errorOutput() ?: $result->output();
        if (trim($text) === '') {
            throw new RuntimeException('ffmpeg probe returned no metadata.');
        }

        $durationMs = 0;
        if (preg_match('/Duration:\s*(\d+):(\d{1,2}):(\d{1,2})(?:\.(\d+))?/', $text, $m)) {
            $durationMs = ((int) $m[1] * 3600 + (int) $m[2] * 60 + (int) $m[3]) * 1000
                + (int) str_pad($m[4] ?? '0', 3, '0');
        }

        $format = 'unknown';
        if (preg_match('/Input #0, ([^,]+),/', $text, $m)) {
            $format = trim($m[1]);
        }

        $audioStreams = [];
        $videoStreams = [];
        $audioCodec = null;
        $sampleRate = null;
        $width = null;
        $height = null;
        $frameRate = null;
        $streamCount = 0;

        foreach (preg_split('/\R/', $text) ?: [] as $line) {
            if (! preg_match('/Stream #\d+:\d+(?:\[[^\]]*\])?(?:\(\w+\))?:\s*(Audio|Video|Subtitle|Data):\s*([A-Za-z0-9_]+)/', $line, $m)) {
                continue;
            }
            $streamCount++;
            $kind = $m[1];
            $codec = rtrim($m[2], ',');
            if ($kind === 'Audio') {
                $audioStreams[] = $codec;
                $audioCodec ??= $codec;
                if (preg_match('/(\d+) Hz/', $line, $hz)) {
                    $sampleRate ??= (int) $hz[1];
                }
            } elseif ($kind === 'Video') {
                $videoStreams[] = $codec;
                if (preg_match('/, (\d{2,5})x(\d{2,5})(?=\s|\s\[|,)/', $line, $res)) {
                    $width ??= (int) $res[1];
                    $height ??= (int) $res[2];
                }
                if (preg_match('/([\d.]+) (?:fps|tbr)/', $line, $fps)) {
                    $frameRate ??= (float) $fps[1];
                }
            }
        }

        $tags = [];
        if (preg_match('/Metadata:\s*
((?:\s{4,}.*
?)+)/', $text, $meta)) {
            foreach (preg_split('/\R/', $meta[1]) ?: [] as $tagLine) {
                if (preg_match('/^\s*([^:
]+?)\s*:\s*(.+)$/', trim($tagLine), $tag)) {
                    $tags[mb_strtolower(trim($tag[1]))] = trim($tag[2]);
                }
            }
        }

        if ($durationMs <= 0 && $streamCount === 0) {
            throw new RuntimeException('ffmpeg probe found no streams or duration.');
        }

        return new ProbeResult(
            format: $format,
            durationMs: $durationMs,
            sizeBytes: is_file($localPath) ? (int) filesize($localPath) : 0,
            audioStreams: $audioStreams,
            videoStreams: $videoStreams,
            streamCount: $streamCount,
            width: $width,
            height: $height,
            frameRate: $frameRate,
            rotation: null,
            audioCodec: $audioCodec,
            sampleRate: $sampleRate,
            tags: $tags,
        );
    }
}
