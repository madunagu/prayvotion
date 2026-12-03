<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('media_assets', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('media_id', 26)->index();
            $table->string('asset_type', 30);
            $table->string('storage_disk', 60);
            $table->string('object_key');
            $table->string('mime_type', 120)->nullable();
            $table->string('codec', 60)->nullable();
            $table->unsignedSmallInteger('width')->nullable();
            $table->unsignedSmallInteger('height')->nullable();
            $table->unsignedBigInteger('bitrate')->nullable();
            $table->unsignedBigInteger('size_bytes')->nullable();
            $table->unsignedInteger('duration_ms')->nullable();
            $table->string('checksum', 128)->nullable();
            $table->string('status', 30)->default('succeeded');
            $table->string('source_asset_id', 26)->nullable();
            $table->string('package_version', 40)->nullable();
            $table->json('metadata')->nullable();
            $table->timestamps();

            $table->index(['media_id', 'asset_type']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('media_assets');
    }
};
