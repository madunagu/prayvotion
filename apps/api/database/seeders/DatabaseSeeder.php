<?php

declare(strict_types=1);

namespace Database\Seeders;

use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        $this->call(RolePermissionSeeder::class);
        $this->call(SearchAliasSeeder::class);
        $this->call(TimelineContentSeeder::class);
        $this->call(SampleLibrarySeeder::class);
        $this->call(CommentSeeder::class);
        $this->call(CategorySeeder::class);
    }
}
