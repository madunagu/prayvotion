<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('event_attendees', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('event_id', 26)->index();
            $table->string('user_id', 26)->index();
            $table->string('status', 20)->default('going');
            $table->timestamps();

            $table->unique(['event_id', 'user_id'], 'event_attendee_unique');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('event_attendees');
    }
};
