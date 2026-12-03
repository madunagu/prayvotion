<?php

declare(strict_types=1);

namespace App\Console\Commands;

use App\Domain\Search\Services\SearchIndexer;
use Illuminate\Console\Command;

class ConsumeSearchOutbox extends Command
{
    protected $signature = 'search:index-outbox {--batch=20}';

    protected $description = 'Consume pending search-index outbox events (idempotent, retrying)';

    public function handle(SearchIndexer $indexer): int
    {
        $count = $indexer->consumeOutbox((int) $this->option('batch'));
        $this->info("Processed {$count} outbox event(s).");

        return self::SUCCESS;
    }
}
