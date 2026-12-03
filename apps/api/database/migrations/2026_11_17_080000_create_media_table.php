<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // One logical media entity with many physical assets (assets arrive in Phase 5).
        // No playback URL is stored here: playback is resolved by the playback service.
        Schema::create('media', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('title');
            $table->text('description')->nullable();
            $table->string('media_type', 20);
            $table->unsignedInteger('duration_ms')->nullable();
            $table->string('primary_language', 16)->nullable();
            $table->string('publication_status', 30)->default('draft')->index();
            $table->string('owner_id', 26)->index();
            $table->timestamp('published_at')->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('media');
    }
};
