<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('categories', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('name')->unique();
            $table->string('slug')->unique();
            $table->text('description')->nullable();
            $table->string('color_token', 40)->nullable();
            $table->timestamps();
        });

        Schema::create('categorizables', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('category_id', 26)->index();
            $table->string('categorizable_type', 20);
            $table->string('categorizable_id', 26);
            $table->timestamp('created_at')->nullable();

            $table->unique(['category_id', 'categorizable_type', 'categorizable_id'], 'categorizable_unique');
            $table->index(['categorizable_type', 'categorizable_id'], 'categorizable_target');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('categorizables');
        Schema::dropIfExists('categories');
    }
};
