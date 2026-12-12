<?php

declare(strict_types=1);

namespace App\Models;

use Database\Factories\ScriptureReferenceFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class ScriptureReference extends Model
{
    /** @use HasFactory<ScriptureReferenceFactory> */
    use HasFactory;

    use HasUlids;

    protected $fillable = [
        'book', 'chapter', 'verse_start', 'verse_end', 'translation', 'text', 'url',
    ];

    public function devotionalLinks(): HasMany
    {
        return $this->hasMany(DevotionalScriptureReference::class, 'scripture_reference_id');
    }

    public function label(): string
    {
        $verse = $this->verse_end !== null && $this->verse_end !== $this->verse_start
            ? "{$this->verse_start}-{$this->verse_end}"
            : (string) $this->verse_start;

        return sprintf('%s %d:%s', $this->book, $this->chapter, $verse);
    }
}
