<?php

declare(strict_types=1);

namespace App\Domain\Transcription\Services;

use App\Domain\Transcription\RawSegment;
use App\Enums\TranscriptSourceType;
use App\Enums\TranscriptStatus;
use App\Models\Transcript;
use App\Models\TranscriptSegment;
use Illuminate\Support\Facades\DB;
use RuntimeException;

/** Creates immutable transcript versions; raw machine output is never overwritten. */
final class TranscriptVersioner
{
    public function createMachineVersion(
        string $mediaId,
        string $language,
        string $modelName,
        string $modelVersion,
        array $configuration,
    ): Transcript {
        return DB::transaction(function () use ($mediaId, $language, $modelName, $modelVersion, $configuration): Transcript {
            $version = (int) (Transcript::query()->where('media_id', $mediaId)->max('version_number') ?? 0) + 1;
            Transcript::query()->where('media_id', $mediaId)->update(['is_current' => false]);

            return Transcript::query()->create([
                'media_id' => $mediaId,
                'language' => $language,
                'source_type' => TranscriptSourceType::Machine,
                'model_name' => $modelName,
                'model_version' => $modelVersion,
                'status' => TranscriptStatus::Draft,
                'version_number' => $version,
                'is_current' => true,
                'configuration' => $configuration,
            ]);
        });
    }

    /**
     * Corrections create a NEW version referencing the machine original. The raw
     * machine version stays immutable and is no longer current.
     *
     * @param  list<array{start_ms: int, end_ms: int, text: string, segment_type?: string, confidence?: float}>  $segments
     */
    public function createCorrection(
        Transcript $source,
        string $createdBy,
        array $segments,
        TranscriptSourceType $correctedSource = TranscriptSourceType::Uploader,
    ): Transcript {
        return DB::transaction(function () use ($source, $createdBy, $segments, $correctedSource): Transcript {
            $version = (int) (Transcript::query()->where('media_id', $source->media_id)->max('version_number') ?? 0) + 1;
            Transcript::query()->where('media_id', $source->media_id)->update(['is_current' => false]);

            $corrected = Transcript::query()->create([
                'media_id' => $source->media_id,
                'language' => $source->language,
                'source_type' => $correctedSource,
                'status' => TranscriptStatus::Corrected,
                'version_number' => $version,
                'is_current' => true,
                'created_by' => $createdBy,
                'source_transcript_id' => $source->getKey(),
                'configuration' => $source->configuration,
            ]);

            foreach ($segments as $index => $segment) {
                $this->assertValidTiming($segment, (int) $segment['start_ms'], (int) $segment['end_ms']);
                TranscriptSegment::query()->create([
                    'transcript_id' => $corrected->getKey(),
                    'media_id' => $source->media_id,
                    'sequence' => $index + 1,
                    'start_ms' => $segment['start_ms'],
                    'end_ms' => $segment['end_ms'],
                    'text' => $segment['text'],
                    'segment_type' => $segment['segment_type'] ?? 'unknown',
                    'confidence' => $segment['confidence'] ?? null,
                ]);
            }

            return $corrected;
        });
    }

    /** @param array<string, mixed> $segment */
    private function assertValidTiming(array $segment, int $start, int $end): void
    {
        if ($start < 0 || $end <= $start) {
            throw new RuntimeException('Invalid transcript segment timing.');
        }
    }

    /** Persists raw machine segments on an existing version. */
    public function storeSegments(Transcript $transcript, array $segments, int $durationMs): void
    {
        foreach (array_values($segments) as $index => $segment) {
            /** @var RawSegment $segment */
            $start = $segment->startMs;
            $end = $segment->endMs;
            $this->assertValidTiming([], $start, $end);
            if ($end > $durationMs + 1000) {
                throw new RuntimeException('Segment exceeds media duration.');
            }
            TranscriptSegment::query()->create([
                'transcript_id' => $transcript->getKey(),
                'media_id' => $transcript->media_id,
                'sequence' => $index + 1,
                'start_ms' => $start,
                'end_ms' => $end,
                'text' => $segment->text,
                'segment_type' => $segment->segmentType,
                'confidence' => $segment->confidence,
            ]);
        }
    }
}
