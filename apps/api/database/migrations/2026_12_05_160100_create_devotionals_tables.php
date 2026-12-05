<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('devotionals', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('author_id', 26)->index();
            $table->string('title'); // theme
            $table->text('summary')->nullable();
            $table->text('body')->nullable();
            $table->string('image_object_key')->nullable();
            $table->string('image_url')->nullable();
            $table->string('publication_status', 30)->default('draft')->index();
            $table->timestamp('published_at')->nullable();
            $table->timestamps();
        });

        Schema::create('devotional_prayer_points', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('devotional_id', 26)->index();
            $table->unsignedSmallInteger('sequence');
            $table->string('title')->nullable();
            $table->text('body');
            $table->timestamps();

            $table->unique(['devotional_id', 'sequence']);
        });

        Schema::create('scripture_references', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('book');
            $table->unsignedSmallInteger('chapter');
            $table->unsignedSmallInteger('verse_start');
            $table->unsignedSmallInteger('verse_end')->nullable();
            $table->string('translation', 20)->default('KJV');
            $table->text('text')->nullable();
            $table->string('url')->nullable();
            $table->timestamps();

            $table->index(['book', 'chapter', 'verse_start']);
        });

        Schema::create('devotional_scripture_references', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('devotional_id', 26)->index();
            $table->string('scripture_reference_id', 26)->index();
            $table->string('prayer_point_id', 26)->nullable()->index();
            $table->string('relation', 20); // theme | prayer_point
            $table->text('context')->nullable();
            $table->timestamps();

            $table->unique(['devotional_id', 'scripture_reference_id', 'relation'], 'devotional_scripture_unique');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('devotional_scripture_references');
        Schema::dropIfExists('scripture_references');
        Schema::dropIfExists('devotional_prayer_points');
        Schema::dropIfExists('devotionals');
    }
};
