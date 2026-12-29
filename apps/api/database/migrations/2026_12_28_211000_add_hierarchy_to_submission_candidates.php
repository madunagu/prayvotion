<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Ordered, labelled people hierarchy on confirmed draft candidates. */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('submission_entity_candidates', function (Blueprint $table): void {
            if (! Schema::hasColumn('submission_entity_candidates', 'role')) {
                $table->string('role', 60)->nullable()->after('entity_id');
            }
            if (! Schema::hasColumn('submission_entity_candidates', 'role_label')) {
                $table->string('role_label', 120)->nullable()->after('role');
            }
            if (! Schema::hasColumn('submission_entity_candidates', 'display_order')) {
                $table->unsignedSmallInteger('display_order')->default(0)->after('role_label');
            }
        });
    }

    public function down(): void
    {
        Schema::table('submission_entity_candidates', function (Blueprint $table): void {
            $columns = [];
            foreach (['role', 'role_label', 'display_order'] as $column) {
                if (Schema::hasColumn('submission_entity_candidates', $column)) {
                    $columns[] = $column;
                }
            }
            if ($columns !== []) {
                $table->dropColumn($columns);
            }
        });
    }
};
