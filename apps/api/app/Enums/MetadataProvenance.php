<?php

declare(strict_types=1);

namespace App\Enums;

enum MetadataProvenance: string
{
    case Source = 'source';          // ffprobe tags / uploader filename hints
    case MachineSuggestion = 'machine_suggestion';
    case UserConfirmed = 'user_confirmed';
    case Administrator = 'administrator';
}
