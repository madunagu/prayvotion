<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('media_submissions', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('media_id', 26)->index();
            $table->string('upload_id', 26)->nullable()->index();
            $table->string('owner_id', 26)->index();
            $table->string('editorial_status', 30)->index();
            $table->unsignedSmallInteger('version_number')->default(1);
            // Snapshot keeps extracted, machine-suggested and user-confirmed values
            // separate so provenance is never lost (plan §5.8, §7.4).
            $table->json('metadata_snapshot')->nullable();
            $table->boolean('rights_confirmed')->default(false);
            $table->string('rights_type', 60)->nullable();
            $table->text('rights_note')->nullable();
            $table->timestamp('submitted_at')->nullable();
            $table->string('reviewed_by', 26)->nullable();
            $table->timestamp('reviewed_at')->nullable();
            $table->text('rejection_reason')->nullable();
            $table->timestamp('published_at')->nullable();
            $table->timestamps();
        });

        // Immutable review history: append-only, never updated.
        Schema::create('submission_reviews', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('submission_id', 26)->index();
            $table->string('reviewer_id', 26)->index();
            $table->string('decision', 30);
            $table->text('reason')->nullable();
            $table->string('request_id', 64)->nullable();
            $table->timestamp('created_at')->nullable()->index();
        });

        Schema::create('submission_revision_requests', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('submission_id', 26)->index();
            $table->string('requested_by', 26)->index();
            $table->text('reason');
            $table->timestamp('resolved_at')->nullable();
            $table->timestamp('created_at')->nullable();
        });

        Schema::create('metadata_extractions', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('submission_id', 26)->index();
            $table->string('field', 80);
            $table->json('extracted_value')->nullable();
            $table->float('confidence')->nullable();
            $table->string('provenance', 40);
            $table->json('raw_evidence')->nullable();
            $table->boolean('user_confirmed')->default(false);
            $table->timestamp('created_at')->nullable();
        });

        Schema::create('submission_entity_candidates', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('submission_id', 26)->index();
            $table->string('entity_type', 40);
            $table->string('entity_id', 26)->nullable();
            $table->string('suggested_name');
            $table->float('confidence')->nullable();
            $table->string('provenance', 40)->nullable();
            $table->string('status', 20)->default('suggested');
            $table->timestamp('created_at')->nullable();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('submission_entity_candidates');
        Schema::dropIfExists('metadata_extractions');
        Schema::dropIfExists('submission_revision_requests');
        Schema::dropIfExists('submission_reviews');
        Schema::dropIfExists('media_submissions');
    }
};
