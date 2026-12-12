<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Str;

return new class extends Migration
{
    public function up(): void
    {
        // Polymorphic likes for media, events, posts and devotionals.
        // Existing media likes (legacy `likes` table) are backfilled so
        // counts stay continuous; LibraryService dual-writes both tables.
        Schema::create('content_likes', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('user_id', 26)->index();
            $table->string('likeable_type', 30);
            $table->string('likeable_id', 26);
            $table->timestamp('created_at')->nullable();

            $table->unique(['user_id', 'likeable_type', 'likeable_id'], 'content_like_unique');
            $table->index(['likeable_type', 'likeable_id']);
        });

        Schema::create('content_views', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('user_id', 26)->index();
            $table->string('viewable_type', 30);
            $table->string('viewable_id', 26);
            $table->timestamp('viewed_at')->nullable()->index();

            $table->index(['viewable_type', 'viewable_id']);
        });

        $legacy = DB::table('likes')->get(['user_id', 'media_id', 'created_at']);
        if ($legacy->isNotEmpty()) {
            DB::table('content_likes')->insert($legacy->map(fn ($row): array => [
                'id' => (string) Str::ulid(),
                'user_id' => $row->user_id,
                'likeable_type' => 'media',
                'likeable_id' => $row->media_id,
                'created_at' => $row->created_at,
            ])->all());
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('content_views');
        Schema::dropIfExists('content_likes');
    }
};
