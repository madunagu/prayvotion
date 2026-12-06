<?php

declare(strict_types=1);

namespace App\Models;

use App\Enums\CategorizableType;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\MorphTo;

class Categorizable extends Model
{
    use HasUlids;

    protected $table = 'categorizables';

    protected $fillable = ['category_id', 'categorizable_type', 'categorizable_id'];

    protected $casts = ['categorizable_type' => CategorizableType::class];

    public const CREATED_AT = 'created_at';

    public const UPDATED_AT = null;

    public function category(): BelongsTo
    {
        return $this->belongsTo(Category::class);
    }

    public function categorizable(): MorphTo
    {
        return $this->morphTo(null, 'categorizable_type', 'categorizable_id');
    }
}
