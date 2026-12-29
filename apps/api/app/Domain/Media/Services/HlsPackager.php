<?php

declare(strict_types=1);

namespace App\Domain\Media\Services;

use App\Domain\Uploads\Contracts\StorageAdapter;
use App\Models\Media;
use App\Models\MediaAsset;
use Illuminate\Support\Facades\Process;
use RuntimeException;
use Throwable;

/**
 * Real HLS packaging with ffmpeg: encodes each planned rendition and builds
 * a master playlist plus per-variant playlists/segments, stored through the
 * storage adapter. Returns the packaged variants consumed by
 * GenerateRenditions (which records asset rows). A failure in one variant
 * does not discard variants that already succeeded (up to the caller).
 */
final class HlsPackager
{
    public function __construct(
        private readonly StorageAdapter $storage,
        private readonly string $ffmpegPath = 'ffmpeg',
        private readonly int $segmentSeconds = 6,
    ) {}

    /**
     * @param  list<array{id: string, bitrate: int}>  $audioProfiles
     * @param  list<array{id: string, height: int, bitrate: int}>  $videoProfiles
     * @return list<array{id: string, duration_ms: int, segments: list<string>}>
     */
    public function package(
        Media $media,
        MediaAsset $original,
        ProbeResult $probe,
        array $audioProfiles,
        array $videoProfiles,
        string $packageVersion = 'v1',
    ): array {
        $tmpDir = storage_path('app/tmp/hls/'.$media->getKey());
        if (! is_dir($tmpDir)) {
            mkdir($tmpDir, 0755, true);
        }
        $sourcePath = $tmpDir.'/source';
        $variants = [];

        try {
            $this->storage->downloadToFile($original->object_key, $sourcePath);

            foreach ($audioProfiles as $profile) {
                $variants[] = $this->encodeVariant(
                    $sourcePath,
                    $tmpDir,
                    $media,
                    'audio',
                    $profile,
                    $probe,
                    $packageVersion,
                );
            }
            foreach ($videoProfiles as $profile) {
                $variants[] = $this->encodeVariant(
                    $sourcePath,
                    $tmpDir,
                    $media,
                    'video',
                    $profile,
                    $probe,
                    $packageVersion,
                );
            }

            if ($variants === []) {
                throw new RuntimeException('No renditions could be packaged.');
            }

            $this->writeMasterPlaylist($media, $variants, $packageVersion);

            return $variants;
        } finally {
            foreach (glob($tmpDir.'/*') ?: [] as $file) {
                if (is_file($file)) {
                    unlink($file);
                }
            }
            if (is_dir($tmpDir)) {
                rmdir($tmpDir);
            }
        }
    }

    /**
     * @param  array{id: string, bitrate: int, height?: int}  $profile
     * @return array{id: string, duration_ms: int, segments: list<string>}
     */
    private function encodeVariant(
        string $sourcePath,
        string $tmpDir,
        Media $media,
        string $kind,
        array $profile,
        ProbeResult $probe,
        string $packageVersion,
    ): array {
        $variantDir = $tmpDir.'/'.$profile['id'];
        if (! is_dir($variantDir)) {
            mkdir($variantDir, 0755, true);
        }
        $playlistPath = $variantDir.'/index.m3u8';
        $segmentPattern = $variantDir.'/seg-%03d.ts';

        $args = [
            $this->ffmpegPath,
            '-y',
            '-i', $sourcePath,
            '-f', 'hls',
            '-hls_time', (string) $this->segmentSeconds,
            '-hls_playlist_type', 'vod',
            '-hls_segment_filename', $segmentPattern,
        ];

        if ($kind === 'audio') {
            $args = array_merge($args, [
                '-vn',
                '-c:a', 'aac',
                '-b:a', (string) ((int) ($profile['bitrate'] ?? 96_000)),
            ]);
        } else {
            $height = (int) ($profile['height'] ?? $probe->height ?? 720);
            $args = array_merge($args, [
                '-vf', "scale=-2:{$height}",
                '-c:v', 'libx264',
                '-preset', 'veryfast',
                '-c:a', 'aac',
                '-b:v', (string) ((int) ($profile['bitrate'] ?? 1_500_000)),
                '-b:a', '128k',
            ]);
        }
        $args[] = $playlistPath;

        try {
            $result = Process::timeout(1800)->run($args);
        } catch (Throwable $exception) {
            throw new RuntimeException('ffmpeg unavailable: '.$exception->getMessage());
        }

        if (! $result->successful() || ! is_file($playlistPath)) {
            throw new RuntimeException(
                "ffmpeg HLS encode failed for {$profile['id']} (exit ".$result->exitCode().'): '
                .trim($result->errorOutput() ?: $result->output())
            );
        }

        $objectPrefix = "packages/{$packageVersion}/{$media->getKey()}/{$profile['id']}";
        $segments = [];
        foreach (glob($variantDir.'/*.ts') ?: [] as $segmentFile) {
            $objectKey = $objectPrefix.'/'.basename($segmentFile);
            $this->storage->putObjectFromFile($objectKey, $segmentFile, 'video/mp2t');
            $segments[] = $objectKey;
        }
        sort($segments);
        $this->storage->putObjectFromFile("{$objectPrefix}/index.m3u8", $playlistPath, 'application/vnd.apple.mpegurl');

        return [
            'id' => $profile['id'],
            'duration_ms' => $probe->durationMs,
            'segments' => $segments,
        ];
    }

    /**
     * @param  list<array{id: string, duration_ms: int, segments: list<string>}>  $variants
     */
    private function writeMasterPlaylist(Media $media, array $variants, string $packageVersion): void
    {
        $lines = ['#EXTM3U', '#EXT-X-VERSION:3'];
        foreach ($variants as $variant) {
            $lines[] = '#EXT-X-STREAM-INF:BANDWIDTH=0';
            $lines[] = "{$variant['id']}/index.m3u8";
        }
        $content = implode("\n", $lines)."\n";

        $tmpFile = tempnam(sys_get_temp_dir(), 'master');
        if ($tmpFile === false) {
            throw new RuntimeException('Could not create master playlist temp file.');
        }
        try {
            file_put_contents($tmpFile, $content);
            $this->storage->putObjectFromFile(
                "packages/{$packageVersion}/{$media->getKey()}/master.m3u8",
                $tmpFile,
                'application/vnd.apple.mpegurl',
            );
        } finally {
            if (is_file($tmpFile)) {
                unlink($tmpFile);
            }
        }
    }
}
