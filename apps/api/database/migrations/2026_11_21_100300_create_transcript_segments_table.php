<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('transcript_segments', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('transcript_id', 26)->index();
            $table->string('media_id', 26)->index();
            $table->unsignedInteger('sequence');
            $table->unsignedInteger('start_ms');
            $table->unsignedInteger('end_ms');
            $table->text('text');
            $table->string('speaker_id', 60)->nullable();
            $table->float('confidence')->nullable();
            $table->string('segment_type', 20)->default('unknown');
            $table->timestamps();

            $table->unique(['transcript_id', 'sequence'], 'transcript_segment_sequence_unique');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('transcript_segments');
    }
};
