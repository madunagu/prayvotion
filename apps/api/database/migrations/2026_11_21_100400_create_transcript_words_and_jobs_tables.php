<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('transcript_words', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('segment_id', 26)->index();
            $table->unsignedSmallInteger('sequence');
            $table->unsignedInteger('start_ms');
            $table->unsignedInteger('end_ms');
            $table->text('text');
            $table->float('confidence')->nullable();

            $table->unique(['segment_id', 'sequence'], 'transcript_word_sequence_unique');
        });

        Schema::create('transcript_jobs', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('media_id', 26)->index();
            $table->string('source_asset_id', 26)->nullable();
            $table->string('model_name', 80)->nullable();
            $table->json('configuration')->nullable();
            $table->string('status', 30)->default('queued');
            $table->unsignedSmallInteger('progress')->default(0);
            $table->unsignedSmallInteger('attempts')->default(0);
            $table->timestamp('started_at')->nullable();
            $table->timestamp('completed_at')->nullable();
            $table->string('error_code', 60)->nullable();
            $table->text('error_detail')->nullable();
            $table->string('correlation_id', 64)->nullable()->index();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('transcript_jobs');
        Schema::dropIfExists('transcript_words');
    }
};
