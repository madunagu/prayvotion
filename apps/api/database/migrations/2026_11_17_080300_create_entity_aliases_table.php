<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('entity_aliases', function (Blueprint $table): void {
            $table->ulid('id')->primary();
            $table->string('aliasable_type');
            $table->ulid('aliasable_id');
            $table->string('alias');
            $table->string('normalized_alias')->index();
            $table->string('source', 30)->default('user'); // user | machine | administrator | imported
            $table->timestamps();

            $table->unique(['aliasable_type', 'aliasable_id', 'normalized_alias'], 'entity_alias_unique');
            $table->index(['aliasable_type', 'normalized_alias'], 'entity_alias_lookup');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('entity_aliases');
    }
};
