<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('media_artists', function (Blueprint $table): void {
            $table->ulid('media_id');
            $table->ulid('artist_id');
            $table->string('contribution_role', 60)->nullable();
            $table->unsignedSmallInteger('display_order')->default(0);
            $table->primary(['media_id', 'artist_id']);
        });

        foreach (['media_events' => 'event_id', 'media_organisations' => 'organisation_id', 'media_genres' => 'genre_id'] as $tableName => $foreignKey) {
            Schema::create($tableName, function (Blueprint $table) use ($foreignKey): void {
                $table->ulid('media_id');
                $table->ulid($foreignKey);
                $table->string('role', 60)->nullable();
                $table->primary(['media_id', $foreignKey]);
            });
        }

        Schema::create('album_media', function (Blueprint $table): void {
            $table->ulid('album_id');
            $table->ulid('media_id');
            $table->unsignedSmallInteger('disc_number')->default(1);
            $table->unsignedSmallInteger('track_number')->nullable();
            $table->primary(['album_id', 'media_id']);
        });

        Schema::create('event_organisations', function (Blueprint $table): void {
            $table->ulid('event_id');
            $table->ulid('organisation_id');
            $table->string('role', 60)->nullable();
            $table->primary(['event_id', 'organisation_id']);
        });

        Schema::create('event_artists', function (Blueprint $table): void {
            $table->ulid('event_id');
            $table->ulid('artist_id');
            $table->string('role', 60)->nullable();
            $table->primary(['event_id', 'artist_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('event_artists');
        Schema::dropIfExists('event_organisations');
        Schema::dropIfExists('album_media');
        foreach (['media_events' => 'event_id', 'media_organisations' => 'organisation_id', 'media_genres' => 'genre_id'] as $tableName => $foreignKey) {
            Schema::dropIfExists($tableName);
        }
        Schema::dropIfExists('media_artists');
    }
};
