<?php

declare(strict_types=1);

namespace App\Console\Commands;

use App\Domain\Search\Services\SearchIndexer;
use Illuminate\Console\Command;

class RebuildSearchIndex extends Command
{
    protected $signature = 'search:rebuild';

    protected $description = 'Build a fresh index from PostgreSQL and atomically swap the alias';

    public function handle(SearchIndexer $indexer): int
    {
        $label = now()->format('YmdHis');
        $index = $indexer->rebuild($label);
        $this->info("Rebuilt and swapped indexes with label {$label} ({$index}).");
        $this->comment('Rollback: re-run search:rebuild with the previous label if needed.');

        return self::SUCCESS;
    }
}
