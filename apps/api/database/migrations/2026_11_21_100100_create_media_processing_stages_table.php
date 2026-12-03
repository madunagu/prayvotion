<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // One row per (media, stage, attempt). Idempotent retries create a new
        // attempt row rather than overwriting history.
        Schema::create('media_processing_stages', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('media_id', 26)->index();
            $table->string('upload_id', 26)->nullable()->index();
            $table->string('stage', 30);
            $table->string('state', 30);
            $table->unsignedSmallInteger('attempt')->default(1);
            $table->string('idempotency_key', 128)->nullable();
            $table->string('correlation_id', 64)->nullable()->index();
            $table->string('worker_version', 40)->nullable();
            $table->unsignedSmallInteger('progress')->default(0);
            $table->timestamp('queued_at')->nullable();
            $table->timestamp('started_at')->nullable();
            $table->timestamp('finished_at')->nullable();
            $table->string('error_category', 60)->nullable();
            $table->text('error_detail')->nullable();
            $table->json('output')->nullable();
            $table->timestamps();

            $table->unique(['media_id', 'stage', 'attempt'], 'media_stage_attempt_unique');
            $table->index(['media_id', 'stage'], 'media_stage_lookup');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('media_processing_stages');
    }
};
