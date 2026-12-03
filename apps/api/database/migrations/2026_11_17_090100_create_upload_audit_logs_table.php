<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('upload_audit_logs', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('upload_id', 26)->index();
            $table->string('actor_id', 26)->index();
            $table->string('action', 60);
            $table->json('context')->nullable();
            $table->string('request_id', 64)->nullable();
            $table->timestamp('created_at')->nullable()->index();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('upload_audit_logs');
    }
};
