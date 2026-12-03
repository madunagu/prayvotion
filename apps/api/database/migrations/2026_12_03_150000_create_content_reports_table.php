<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('content_reports', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('reporter_id', 26)->index();
            $table->string('target_type', 60);
            $table->string('target_id', 26);
            $table->string('reason', 80);
            $table->text('detail')->nullable();
            $table->string('status', 20)->default('open')->index();
            $table->string('resolved_by', 26)->nullable();
            $table->timestamp('resolved_at')->nullable();
            $table->timestamps();

            $table->index(['target_type', 'target_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('content_reports');
    }
};
