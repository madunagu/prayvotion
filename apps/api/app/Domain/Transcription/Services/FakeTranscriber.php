<?php

declare(strict_types=1);

namespace App\Domain\Transcription\Services;

use App\Domain\Transcription\Contracts\Transcriber;
use App\Domain\Transcription\RawSegment;
use App\Domain\Transcription\TranscriptionResult;

/** Deterministic transcriber for tests; models chunk-relative segment times. */
final class FakeTranscriber implements Transcriber
{
    /** @var array<string, TranscriptionResult> */
    private array $results = [];

    public function register(string $audioPath, TranscriptionResult $result): void
    {
        $this->results[$audioPath] = $result;
    }

    public function transcribe(string $audioPath, string $language = 'auto'): TranscriptionResult
    {
        return $this->results[$audioPath] ?? new TranscriptionResult('en', [
            new RawSegment(0, 1000, 'mocked speech', 0.9, 'speech'),
        ]);
    }

    public function modelName(): string
    {
        return 'fake-whisper';
    }

    public function modelVersion(): string
    {
        return 'test-v1';
    }
}
