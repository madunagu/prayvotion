<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('comment_reactions', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('comment_id', 26)->index();
            $table->string('user_id', 26)->index();
            $table->string('reaction', 20);
            $table->timestamps();

            $table->unique(['comment_id', 'user_id'], 'comment_reaction_unique');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('comment_reactions');
    }
};
