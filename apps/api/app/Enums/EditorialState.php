<?php

declare(strict_types=1);

namespace App\Enums;

/** Editorial state — deliberately separate from technical processing state. */
enum EditorialState: string
{
    case Draft = 'draft';
    case AwaitingDetails = 'awaiting_details';
    case ReadyForSubmission = 'ready_for_submission';
    case PendingApproval = 'pending_approval';
    case Approved = 'approved';
    case Rejected = 'rejected';
    case NeedsRevision = 'needs_revision';
    case Withdrawn = 'withdrawn';
}
