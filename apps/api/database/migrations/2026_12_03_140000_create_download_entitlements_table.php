<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('download_entitlements', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('user_id', 26)->index();
            $table->string('media_id', 26)->index();
            $table->string('status', 20)->default('active');
            $table->timestamp('granted_at')->nullable();
            $table->timestamp('expires_at')->nullable();
            $table->timestamps();

            $table->unique(['user_id', 'media_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('download_entitlements');
    }
};
