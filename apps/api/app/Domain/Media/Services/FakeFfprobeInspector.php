<?php

declare(strict_types=1);

namespace App\Domain\Media\Services;

use App\Domain\Media\Contracts\FfprobeInspector;

/** Deterministic inspector for tests. Production uses an isolated ffprobe worker. */
final class FakeFfprobeInspector implements FfprobeInspector
{
    /** @var array<string, ProbeResult> */
    private array $results = [];

    public function register(string $objectKey, ProbeResult $result): void
    {
        $this->results[$objectKey] = $result;
    }

    public function inspect(string $objectKey): ProbeResult
    {
        return $this->results[$objectKey] ?? throw new \RuntimeException('No probe result registered.');
    }
}
