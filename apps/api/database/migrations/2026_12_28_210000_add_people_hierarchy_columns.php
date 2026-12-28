<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * People hierarchy (see docs/architecture/people-hierarchy-schema.md):
 * media_artists already carries contribution_role + display_order; this adds
 * the same ordered, labelled shape to event_artists and creates the
 * organisation_artists church-team pivot. `role_label` is the display label
 * ("Lead Worshipper", "Guest Minister"); `role` remains the machine key
 * used by existing clients/filters.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('event_artists', function (Blueprint $table): void {
            if (! Schema::hasColumn('event_artists', 'display_order')) {
                $table->unsignedSmallInteger('display_order')->default(0)->after('role');
            }
            if (! Schema::hasColumn('event_artists', 'role_label')) {
                $table->string('role_label', 120)->nullable()->after('role');
            }
        });

        Schema::table('media_artists', function (Blueprint $table): void {
            if (! Schema::hasColumn('media_artists', 'role_label')) {
                $table->string('role_label', 120)->nullable()->after('contribution_role');
                $table->string('contribution_role', 60)->nullable()->change();
            }
        });

        foreach (['event_organisations', 'media_events', 'media_organisations', 'media_genres'] as $pivotTable) {
            Schema::table($pivotTable, function (Blueprint $table): void {
                if (! Schema::hasColumn($table->getTable(), 'role_label')) {
                    $table->string('role_label', 120)->nullable()->after('role');
                }
                if (! Schema::hasColumn($table->getTable(), 'display_order')) {
                    $table->unsignedSmallInteger('display_order')->default(0)->after('role_label');
                }
            });
        }

        if (! Schema::hasTable('organisation_artists')) {
            Schema::create('organisation_artists', function (Blueprint $table): void {
                $table->ulid('organisation_id');
                $table->ulid('artist_id');
                $table->string('role', 60)->nullable();
                $table->string('role_label', 120)->nullable();
                $table->unsignedSmallInteger('display_order')->default(0);
                $table->primary(['organisation_id', 'artist_id']);
                $table->index(['artist_id', 'display_order']);
            });
        }
    }

    public function down(): void
    {
        foreach (['event_organisations', 'media_events', 'media_organisations', 'media_genres'] as $pivotTable) {
            Schema::table($pivotTable, function (Blueprint $table): void {
                $columns = [];
                if (Schema::hasColumn($table->getTable(), 'role_label')) {
                    $columns[] = 'role_label';
                }
                if (Schema::hasColumn($table->getTable(), 'display_order')) {
                    $columns[] = 'display_order';
                }
                if ($columns !== []) {
                    $table->dropColumn($columns);
                }
            });
        }

        Schema::dropIfExists('organisation_artists');

        Schema::table('media_artists', function (Blueprint $table): void {
            if (Schema::hasColumn('media_artists', 'role_label')) {
                $table->dropColumn('role_label');
            }
        });

        Schema::table('event_artists', function (Blueprint $table): void {
            $columns = [];
            if (Schema::hasColumn('event_artists', 'display_order')) {
                $columns[] = 'display_order';
            }
            if (Schema::hasColumn('event_artists', 'role_label')) {
                $columns[] = 'role_label';
            }
            if ($columns !== []) {
                $table->dropColumn($columns);
            }
        });
    }
};
