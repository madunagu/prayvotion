<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('comments', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('user_id', 26)->index();
            $table->string('commentable_type', 20);
            $table->string('commentable_id', 26);
            $table->string('parent_id', 26)->nullable()->index();
            $table->text('body');
            $table->string('status', 20)->default('visible');
            $table->text('hidden_reason')->nullable();
            $table->string('moderated_by', 26)->nullable();
            $table->timestamp('moderated_at')->nullable();
            $table->timestamps();

            $table->index(['commentable_type', 'commentable_id', 'status', 'created_at'], 'comments_target_index');
            $table->index(['user_id', 'created_at'], 'comments_author_index');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('comments');
    }
};
