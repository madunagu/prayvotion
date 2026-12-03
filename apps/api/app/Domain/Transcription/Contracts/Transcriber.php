<?php

declare(strict_types=1);

namespace App\Domain\Transcription\Contracts;

use App\Domain\Transcription\TranscriptionResult;

/** Replaceable transcription backend (faster-whisper, whisper.cpp, etc.). */
interface Transcriber
{
    public function transcribe(string $audioPath, string $language = 'auto'): TranscriptionResult;

    public function modelName(): string;

    public function modelVersion(): string;
}
