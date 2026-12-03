<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        foreach (['artists', 'organisations', 'genres', 'contributors'] as $tableName) {
            Schema::create($tableName, function (Blueprint $table): void {
                $table->ulid('id')->primary();
                $table->string('name');
                $table->string('normalized_name')->index();
                $table->text('description')->nullable();
                $table->timestamps();
            });
        }

        Schema::create('venues', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('name');
            $table->string('normalized_name')->index();
            $table->text('address')->nullable();
            $table->string('location_id', 26)->nullable()->index();
            $table->timestamps();
        });

        Schema::create('locations', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('name');
            $table->string('normalized_name')->index();
            $table->string('parent_id', 26)->nullable()->index();
            // PostGIS geometry is added in a production-only migration; decimal
            // columns keep the schema portable for tests. Precision/source are
            // stored so vague transcription is never treated as an exact point.
            $table->decimal('latitude', 10, 7)->nullable();
            $table->decimal('longitude', 10, 7)->nullable();
            $table->string('coordinates_precision', 30)->nullable();
            $table->string('coordinates_source', 60)->nullable();
            $table->timestamps();
        });

        Schema::create('albums', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('title');
            $table->string('normalized_name')->index();
            $table->text('description')->nullable();
            $table->timestamp('released_at')->nullable();
            $table->timestamps();
        });

        Schema::create('events', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('name');
            $table->string('normalized_name')->index();
            $table->text('description')->nullable();
            $table->timestamp('starts_at')->nullable();
            $table->timestamp('ends_at')->nullable();
            $table->string('venue_id', 26)->nullable()->index();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('events');
        Schema::dropIfExists('albums');
        Schema::dropIfExists('locations');
        Schema::dropIfExists('venues');
        foreach (['artists', 'organisations', 'genres', 'contributors'] as $tableName) {
            Schema::dropIfExists($tableName);
        }
    }
};
