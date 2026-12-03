<?php

declare(strict_types=1);

namespace App\Enums;

/** Technical processing state — kept separate from editorial/publication state. */
enum ProcessingState: string
{
    case Queued = 'queued';
    case Running = 'running';
    case Succeeded = 'succeeded';
    case RetryableFailed = 'retryable_failed';
    case PermanentFailed = 'permanent_failed';
    case Cancelled = 'cancelled';
}
