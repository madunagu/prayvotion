<?php

declare(strict_types=1);

namespace App\Domain\Transcription\Services;

use App\Domain\Transcription\Contracts\Transcriber;
use App\Domain\Transcription\RawSegment;
use App\Domain\Transcription\TranscriptionResult;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Process;
use RuntimeException;
use Throwable;

/**
 * Real transcription via a local faster-whisper CLI (or any CLI emitting
 * SRT). The CLI is invoked with an argv array (never a shell string):
 *
 *   WHISPER_CMD "/path/to/audio.wav#part=N" [language]
 *
 * Per the Transcriber contract, `$audioPath` arrives as e.g.
 * `audio.mp4#part=2`; this adapter strips the marker (the caller already
 * sliced the file) and asks the CLI for SRT on stdout, then parses segment
 * timestamps with a tolerant SRT parser. Chunk-relative times are
 * preserved; ChunkResultMerger applies the global offsets.
 *
 * Configure with WHISPER_CMD in .env (e.g. `python -m whisper ...` or a
 * wrapper script). When unset, transcription fails retryably (stage stays
 * retryable_failed) instead of fabricating segments.
 */
final class WhisperTranscriber implements Transcriber
{
    /** @param string $whisperCmd Shell-free command template; placeholders {file} and {lang} are substituted as argv tokens. */
    public function __construct(
        private readonly ?string $whisperCmd = null,
        private readonly string $modelName = 'faster-whisper',
        private readonly string $modelVersion = 'local',
    ) {}

    public function transcribe(string $audioPath, string $language = 'auto'): TranscriptionResult
    {
        if ($this->whisperCmd === null || trim($this->whisperCmd) === '') {
            Log::warning('WhisperTranscriber: WHISPER_CMD not configured; transcription unavailable.');
            throw new RuntimeException('Transcription backend is not configured (WHISPER_CMD).');
        }

        // Strip the orchestrator's chunk marker; the model sees the real file.
        $file = preg_replace('/#part=\d+$/', '', $audioPath) ?? $audioPath;

        $argv = $this->buildArgv($file, $language);
        try {
            $result = Process::timeout(1800)->run($argv);
        } catch (Throwable $exception) {
            throw new RuntimeException('Whisper CLI unavailable: '.$exception->getMessage());
        }

        if (! $result->successful()) {
            throw new RuntimeException(
                'Whisper CLI failed (exit '.$result->exitCode().'): '.trim($result->errorOutput() ?: $result->output())
            );
        }

        $segments = $this->parseSrt($result->output());

        return new TranscriptionResult($language !== 'auto' ? $language : 'und', $segments);
    }

    public function modelName(): string
    {
        return $this->modelName;
    }

    public function modelVersion(): string
    {
        return $this->modelVersion;
    }

    /**
     * Splits the configured command into argv tokens. `{file}` and `{lang}`
     * are replaced per-token (no shell expansion: arguments are passed as an
     * argv array to Symfony Process).
     *
     * @return list<string>
     */
    private function buildArgv(string $file, string $language): array
    {
        $tokens = preg_split('/\s+/', trim((string) $this->whisperCmd)) ?: [];
        $usedFile = false;
        $usedLang = false;
        $argv = [];
        foreach ($tokens as $token) {
            if ($token === '{file}') {
                $argv[] = $file;
                $usedFile = true;
            } elseif ($token === '{lang}') {
                $argv[] = $language;
                $usedLang = true;
            } elseif (str_contains($token, '{file}') || str_contains($token, '{lang}')) {
                $argv[] = str_replace(['{file}', '{lang}'], [$file, $language], $token);
                $usedFile = $usedFile || str_contains($token, '{file}');
                $usedLang = $usedLang || str_contains($token, '{lang}');
            } else {
                $argv[] = $token;
            }
        }
        if (! $usedFile) {
            $argv[] = $file;
        }
        if (! $usedLang && count($argv) > 1) {
            $argv[] = $language;
        }

        return $argv;
    }

    /**
     * Tolerant SRT parser: cue number, `HH:MM:SS,mmm --> HH:MM:SS,mmm`,
     * text lines. Returns segments with chunk-relative milliseconds.
     *
     * @return list<RawSegment>
     */
    private function parseSrt(string $srt): array
    {
        $segments = [];
        $blocks = preg_split('/\R{2,}/', trim($srt)) ?: [];
        foreach ($blocks as $block) {
            $lines = array_values(array_filter(explode("\n", str_replace("\r\n", "\n", $block)), static fn (string $l): bool => trim($l) !== ''));
            if (count($lines) < 2) {
                continue;
            }
            $timeLineIndex = null;
            foreach ($lines as $i => $line) {
                if (str_contains($line, '-->')) {
                    $timeLineIndex = $i;
                    break;
                }
            }
            if ($timeLineIndex === null) {
                continue;
            }
            [$start, $end] = array_map('trim', explode('-->', $lines[$timeLineIndex], 2));
            $startMs = $this->srtTimestampToMs($start);
            $endMs = $this->srtTimestampToMs($end);
            if ($startMs === null || $endMs === null || $endMs <= $startMs) {
                continue;
            }
            $text = trim(implode(' ', array_slice($lines, $timeLineIndex + 1)));
            if ($text === '') {
                continue;
            }
            $segments[] = new RawSegment($startMs, $endMs, $text, null, 'speech');
        }

        return $segments;
    }

    private function srtTimestampToMs(string $timestamp): ?int
    {
        if (! preg_match('/^(\d+):(\d{2}):(\d{2})[,.](\d{1,3})$/', trim($timestamp), $m)) {
            return null;
        }
        $hours = (int) $m[1];
        $minutes = (int) $m[2];
        $seconds = (int) $m[3];
        $millis = (int) str_pad($m[4], 3, '0');

        return (($hours * 60 + $minutes) * 60 + $seconds) * 1000 + $millis;
    }
}
