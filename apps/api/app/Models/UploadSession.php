<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\UploadState;
use Database\Factories\UploadSessionFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class UploadSession extends Model
{
    /** @use HasFactory<UploadSessionFactory> */
    use HasFactory;

    use HasUlids;

    protected $fillable = [
        'owner_id',
        'idempotency_key',
        'intended_media_type',
        'original_filename',
        'declared_mime_type',
        'declared_size',
        'expected_checksum',
        'checksum_algorithm',
        'storage_disk',
        'object_key',
        'multipart_upload_id',
        'part_size',
        'total_parts',
        'completed_parts',
        'state',
        'expires_at',
        'completed_at',
        'last_activity_at',
        'failure_code',
        'failure_message',
        'verified_object_key',
    ];

    protected $casts = [
        'declared_size' => 'integer',
        'part_size' => 'integer',
        'total_parts' => 'integer',
        'completed_parts' => 'array',
        'state' => UploadState::class,
        'expires_at' => 'datetime',
        'completed_at' => 'datetime',
        'last_activity_at' => 'datetime',
    ];

    public function isActive(): bool
    {
        return $this->state === UploadState::Created
            || $this->state === UploadState::Uploading
            || $this->state === UploadState::Verifying;
    }
}
