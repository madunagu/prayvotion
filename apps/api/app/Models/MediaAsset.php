<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\AssetType;
use Database\Factories\MediaAssetFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class MediaAsset extends Model
{
    /** @use HasFactory<MediaAssetFactory> */
    use HasFactory;

    use HasUlids;

    protected $fillable = [
        'media_id', 'asset_type', 'storage_disk', 'object_key', 'mime_type', 'codec',
        'width', 'height', 'bitrate', 'size_bytes', 'duration_ms', 'checksum', 'status',
        'source_asset_id', 'package_version', 'metadata',
    ];

    protected $casts = [
        'asset_type' => AssetType::class,
        'metadata' => 'array',
        'width' => 'integer',
        'height' => 'integer',
        'bitrate' => 'integer',
        'size_bytes' => 'integer',
        'duration_ms' => 'integer',
    ];
}
