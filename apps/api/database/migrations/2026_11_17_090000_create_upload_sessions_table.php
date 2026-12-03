<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('upload_sessions', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('owner_id', 26)->index();
            $table->string('idempotency_key', 128);
            $table->string('intended_media_type', 20);
            $table->string('original_filename');
            $table->string('declared_mime_type', 120)->nullable();
            $table->unsignedBigInteger('declared_size');
            $table->string('expected_checksum', 128)->nullable();
            $table->string('checksum_algorithm', 20)->nullable();

            // Opaque, server-generated storage key — never derived from user filename.
            $table->string('storage_disk', 60);
            $table->string('object_key')->unique();
            $table->string('multipart_upload_id', 255)->nullable();
            $table->unsignedBigInteger('part_size');
            $table->unsignedInteger('total_parts')->default(0);
            $table->json('completed_parts')->nullable();

            $table->string('state', 30)->index();
            $table->timestamp('expires_at')->index();
            $table->timestamp('completed_at')->nullable();
            $table->timestamp('last_activity_at')->nullable();
            $table->string('failure_code', 60)->nullable();
            $table->text('failure_message')->nullable();
            $table->string('verified_object_key', 512)->nullable();
            $table->timestamps();

            $table->unique(['owner_id', 'idempotency_key']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('upload_sessions');
    }
};
