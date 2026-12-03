<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // Transactional outbox: the state change and its index event are written
        // in the SAME transaction. Phase 8 consumes these events.
        Schema::create('search_index_outbox', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('event_type', 60);
            $table->string('aggregate_type', 40);
            $table->string('aggregate_id', 26)->index();
            $table->json('payload')->nullable();
            $table->string('status', 20)->default('pending');
            $table->unsignedSmallInteger('attempts')->default(0);
            $table->string('last_error', 255)->nullable();
            $table->timestamp('available_at')->nullable();
            $table->timestamp('processed_at')->nullable();
            $table->timestamps();

            $table->index(['status', 'available_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('search_index_outbox');
    }
};
