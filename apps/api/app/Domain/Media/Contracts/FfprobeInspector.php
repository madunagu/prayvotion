<?php

declare(strict_types=1);

namespace App\Domain\Media\Contracts;

use App\Domain\Media\Services\ProbeResult;

interface FfprobeInspector
{
    /** Probe a private object. Never trust client-declared duration/codecs. */
    public function inspect(string $objectKey): ProbeResult;
}
