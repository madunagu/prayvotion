<?php

declare(strict_types=1);

namespace Tests\Unit\Media;

use App\Domain\Media\Services\ProbeResult;
use App\Domain\Media\Services\RenditionPlanner;
use Tests\TestCase;

class RenditionPlannerTest extends TestCase
{
    public function test_video_renditions_never_upscale_source(): void
    {
        $probe = new ProbeResult('mov,mp4', 60_000, 1_000_000, ['aac'], ['h264'], 2, width: 640, height: 360);

        $renditions = (new RenditionPlanner)->videoRenditions($probe);

        $this->assertSame(['video-360'], array_column($renditions, 'id'));
    }

    public function test_higher_resolution_source_gets_more_profiles(): void
    {
        $probe = new ProbeResult('mov,mp4', 60_000, 1_000_000, ['aac'], ['h264'], 2, width: 1920, height: 1080);

        $renditions = (new RenditionPlanner)->videoRenditions($probe);

        $this->assertSame(['video-360', 'video-480', 'video-720', 'video-1080'], array_column($renditions, 'id'));
    }

    public function test_audio_source_gets_no_video_renditions(): void
    {
        $probe = new ProbeResult('mp3', 60_000, 1_000_000, ['mp3'], [], 1);

        $this->assertSame([], (new RenditionPlanner)->videoRenditions($probe));
    }

    public function test_audio_renditions_bounded_by_source_bitrate(): void
    {
        // ~128kbps source (1MB over 60s) should not advertise higher profiles.
        $probe = new ProbeResult('mp3', 60_000, 1_000_000, ['mp3'], [], 1, audioCodec: 'mp3');

        $renditions = (new RenditionPlanner)->audioRenditions($probe);

        $bitrates = array_column($renditions, 'bitrate');
        $this->assertNotEmpty($bitrates);
        $this->assertLessThanOrEqual(150_000, max($bitrates));
    }
}
