<?php

declare(strict_types=1);

namespace App\Domain\Media\Services;

/** Versioned encoding profiles — never hard-coded per call site. */
final class RenditionPlanner
{
    /** @var array<string, list<array{id: string, height: int, bitrate: int}>> */
    private const VIDEO_PROFILES = [
        'v1' => [
            ['id' => 'video-360', 'height' => 360, 'bitrate' => 800_000],
            ['id' => 'video-480', 'height' => 480, 'bitrate' => 1_500_000],
            ['id' => 'video-720', 'height' => 720, 'bitrate' => 3_000_000],
            ['id' => 'video-1080', 'height' => 1080, 'bitrate' => 6_000_000],
        ],
    ];

    /** @var array<string, list<array{id: string, bitrate: int, codec: string}>> */
    private const AUDIO_PROFILES = [
        'v1' => [
            ['id' => 'audio-64', 'bitrate' => 64_000, 'codec' => 'aac'],
            ['id' => 'audio-96', 'bitrate' => 96_000, 'codec' => 'aac'],
            ['id' => 'audio-128', 'bitrate' => 128_000, 'codec' => 'aac'],
            ['id' => 'audio-192', 'bitrate' => 192_000, 'codec' => 'aac'],
        ],
    ];

    /** @return list<array{id: string, height: int, bitrate: int}> */
    public function videoRenditions(ProbeResult $probe, string $version = 'v1'): array
    {
        if ($probe->height === null) {
            return [];
        }

        // Never upscale: only profiles at or below the source height.
        return array_values(array_filter(
            self::VIDEO_PROFILES[$version],
            static fn (array $profile): bool => $profile['height'] <= $probe->height,
        ));
    }

    /** @return list<array{id: string, bitrate: int, codec: string}> */
    public function audioRenditions(ProbeResult $probe, string $version = 'v1'): array
    {
        if ($probe->audioStreams === []) {
            return [];
        }

        // Derive a rough source bitrate ceiling from size/duration when codec
        // bitrate is unavailable; never advertise a profile above the source.
        $sourceBitrate = $probe->durationMs > 0
            ? (int) (($probe->sizeBytes * 8) / ($probe->durationMs / 1000))
            : 0;

        return array_values(array_filter(
            self::AUDIO_PROFILES[$version],
            static fn (array $profile): bool => $sourceBitrate === 0 || $profile['bitrate'] <= $sourceBitrate,
        ));
    }
}
