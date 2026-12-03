<?php

declare(strict_types=1);

namespace App\Enums;

enum UploadState: string
{
    case Created = 'created';
    case Uploading = 'uploading';
    case Verifying = 'verifying';
    case Completed = 'completed';
    case Failed = 'failed';
    case Cancelled = 'cancelled';
    case Expired = 'expired';
}
