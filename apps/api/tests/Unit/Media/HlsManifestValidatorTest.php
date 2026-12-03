<?php

declare(strict_types=1);

namespace Tests\Unit\Media;

use App\Domain\Media\Services\HlsManifestValidator;
use Tests\TestCase;

class HlsManifestValidatorTest extends TestCase
{
    public function test_aligned_variants_pass(): void
    {
        $variants = [
            ['id' => 'audio-96', 'duration_ms' => 60_000, 'segments' => ['a0.ts', 'a1.ts']],
            ['id' => 'video-720', 'duration_ms' => 60_000, 'segments' => ['v0.ts', 'v1.ts']],
        ];

        $result = (new HlsManifestValidator)->validate($variants, 60_000);

        $this->assertTrue($result['ok']);
        $this->assertSame(60_000, $result['duration_ms']);
    }

    public function test_misaligned_timelines_are_rejected(): void
    {
        $variants = [
            ['id' => 'audio', 'duration_ms' => 60_000, 'segments' => ['a.ts']],
            ['id' => 'video', 'duration_ms' => 50_000, 'segments' => ['v.ts']],
        ];

        $result = (new HlsManifestValidator)->validate($variants, 60_000);

        $this->assertFalse($result['ok']);
        $this->assertSame('timeline_mismatch', $result['reason']);
    }

    public function test_duplicate_segments_are_rejected(): void
    {
        $variants = [
            ['id' => 'audio', 'duration_ms' => 60_000, 'segments' => ['a.ts', 'a.ts']],
        ];

        $result = (new HlsManifestValidator)->validate($variants, 60_000);

        $this->assertFalse($result['ok']);
        $this->assertSame('duplicate_segment', $result['reason']);
    }

    public function test_empty_package_is_rejected(): void
    {
        $result = (new HlsManifestValidator)->validate([], 60_000);

        $this->assertFalse($result['ok']);
        $this->assertSame('no_variants', $result['reason']);
    }
}
