<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('playlists', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('user_id', 26)->index();
            $table->string('title');
            $table->text('description')->nullable();
            $table->string('cover_object_key')->nullable();
            $table->string('visibility', 20)->default('private');
            $table->timestamps();
        });

        Schema::create('playlist_items', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('playlist_id', 26)->index();
            $table->string('media_id', 26)->index();
            $table->unsignedInteger('position');
            $table->string('added_by', 26)->nullable();
            $table->timestamps();

            $table->unique(['playlist_id', 'media_id']);
            $table->index(['playlist_id', 'position']);
        });

        Schema::create('likes', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('user_id', 26)->index();
            $table->string('media_id', 26)->index();
            $table->timestamp('created_at')->nullable();

            $table->unique(['user_id', 'media_id']);
        });

        Schema::create('follows', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('user_id', 26)->index();
            $table->string('followable_type', 60);
            $table->string('followable_id', 26);
            $table->timestamp('created_at')->nullable();

            $table->unique(['user_id', 'followable_type', 'followable_id'], 'follow_unique');
            $table->index(['followable_type', 'followable_id']);
        });

        // Milestones only — never one write per playback position tick.
        Schema::create('playback_history', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('user_id', 26)->index();
            $table->string('media_id', 26)->index();
            $table->timestamp('played_at')->nullable()->index();
            $table->unsignedInteger('position_ms')->default(0);
            $table->boolean('completed')->default(false);
            $table->string('source', 30)->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('playback_history');
        Schema::dropIfExists('follows');
        Schema::dropIfExists('likes');
        Schema::dropIfExists('playlist_items');
        Schema::dropIfExists('playlists');
    }
};
