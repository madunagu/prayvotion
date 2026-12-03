<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // Curated, version-controlled vocabulary for biblical names, worship terms,
        // ministers and recurrent ASR confusions. Never rewrites canonical text.
        Schema::create('search_aliases', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('canonical_term');
            $table->string('variant');
            $table->string('language', 16)->default('en');
            $table->string('category', 40)->nullable();
            $table->string('provenance', 40)->nullable();
            $table->string('review_status', 20)->default('approved');
            $table->timestamps();

            $table->unique(['variant', 'language'], 'search_alias_variant_unique');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('search_aliases');
    }
};
