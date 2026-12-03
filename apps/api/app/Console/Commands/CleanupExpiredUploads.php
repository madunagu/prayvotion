<?php

declare(strict_types=1);

namespace App\Console\Commands;

use App\Domain\Uploads\Actions\ExpireStaleUploads;
use Illuminate\Console\Command;

class CleanupExpiredUploads extends Command
{
    protected $signature = 'uploads:cleanup';

    protected $description = 'Abort expired multipart upload sessions (never deletes completed originals)';

    public function handle(ExpireStaleUploads $action): int
    {
        $count = $action->execute();
        $this->info("Expired {$count} upload session(s).");

        return self::SUCCESS;
    }
}
