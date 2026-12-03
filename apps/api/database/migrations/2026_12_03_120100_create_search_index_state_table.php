<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // Tracks outbox consumption and rebuild/swap state per index.
        Schema::create('search_index_state', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('index_name')->unique();
            $table->string('active_index')->nullable();
            $table->unsignedBigInteger('last_outbox_id')->nullable();
            $table->unsignedBigInteger('document_count')->default(0);
            $table->timestamp('last_reconciled_at')->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('search_index_state');
    }
};
