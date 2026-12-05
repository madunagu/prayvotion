<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('written_posts', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('author_id', 26)->index();
            $table->string('title');
            $table->text('body');
            $table->string('excerpt')->nullable();
            $table->string('publication_status', 30)->default('draft')->index();
            $table->timestamp('published_at')->nullable();
            $table->timestamps();
        });

        Schema::create('post_images', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('post_id', 26)->index();
            $table->unsignedSmallInteger('sequence');
            $table->string('image_object_key')->nullable();
            $table->string('image_url')->nullable();
            $table->string('caption')->nullable();
            $table->string('alt_text')->nullable();
            $table->timestamps();

            $table->unique(['post_id', 'sequence']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('post_images');
        Schema::dropIfExists('written_posts');
    }
};
