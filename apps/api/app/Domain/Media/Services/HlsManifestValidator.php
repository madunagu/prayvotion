<?php

declare(strict_types=1);

namespace App\Domain\Media\Services;

use RuntimeException;

/** Validates a packaging result before a rendition package is marked ready. */
final class HlsManifestValidator
{
    /**
     * @param  list<array{id: string, duration_ms: int, segments: list<string>}>  $variants
     * @return array{ok: true, duration_ms: int}|array{ok: false, reason: string}
     */
    public function validate(array $variants, int $expectedDurationMs): array
    {
        if ($variants === []) {
            return ['ok' => false, 'reason' => 'no_variants'];
        }

        $durations = [];
        foreach ($variants as $variant) {
            if ($variant['segments'] === []) {
                return ['ok' => false, 'reason' => 'empty_variant'];
            }
            if ($variant['duration_ms'] <= 0) {
                return ['ok' => false, 'reason' => 'invalid_duration'];
            }
            if (count(array_unique($variant['segments'])) !== count($variant['segments'])) {
                return ['ok' => false, 'reason' => 'duplicate_segment'];
            }
            $durations[] = $variant['duration_ms'];
        }

        // All variants must share one canonical timeline (within one tolerance).
        $max = max($durations);
        $min = min($durations);
        if (($max - $min) > 500) {
            return ['ok' => false, 'reason' => 'timeline_mismatch'];
        }
        if (abs($max - $expectedDurationMs) > 1000) {
            return ['ok' => false, 'reason' => 'duration_mismatch'];
        }

        return ['ok' => true, 'duration_ms' => $max];
    }

    public function assertValid(array $variants, int $expectedDurationMs): void
    {
        $result = $this->validate($variants, $expectedDurationMs);
        if (! $result['ok']) {
            throw new RuntimeException('HLS package validation failed: '.$result['reason']);
        }
    }
}
