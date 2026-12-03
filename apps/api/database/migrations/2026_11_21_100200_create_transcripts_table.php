<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // Each correction/version is immutable; raw machine output is never
        // overwritten. Only one version per media is is_current.
        Schema::create('transcripts', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('media_id', 26)->index();
            $table->string('language', 16)->nullable();
            $table->string('source_type', 30);
            $table->string('model_name', 80)->nullable();
            $table->string('model_version', 40)->nullable();
            $table->string('status', 30)->default('draft');
            $table->unsignedSmallInteger('version_number');
            $table->boolean('is_current')->default(false);
            $table->string('created_by', 26)->nullable();
            $table->timestamp('verified_at')->nullable();
            $table->string('source_transcript_id', 26)->nullable();
            $table->json('configuration')->nullable();
            $table->timestamps();

            $table->unique(['media_id', 'version_number'], 'transcript_version_unique');
            $table->index(['media_id', 'is_current'], 'transcript_current_lookup');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('transcripts');
    }
};
