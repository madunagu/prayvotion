<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('entity_images', function (Blueprint $table) {
            $table->ulid('id')->primary();
            $table->string('imageable_type', 40);
            $table->string('imageable_id', 26);
            $table->string('image_url', 2000);
            $table->string('caption', 255)->nullable();
            $table->unsignedInteger('sequence')->default(0);
            $table->timestamps();
            $table->index(['imageable_type', 'imageable_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('entity_images');
    }
};
