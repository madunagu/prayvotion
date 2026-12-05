<?php

declare(strict_types=1);

namespace App\Models;

use Database\Factories\DevotionalPrayerPointFactory;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class DevotionalPrayerPoint extends Model
{
    /** @use HasFactory<DevotionalPrayerPointFactory> */
    use HasFactory;

    use HasUlids;

    protected $fillable = ['devotional_id', 'sequence', 'title', 'body'];

    protected $casts = ['sequence' => 'integer'];

    public function scriptureLinks(): HasMany
    {
        return $this->hasMany(DevotionalScriptureReference::class, 'prayer_point_id');
    }
}
