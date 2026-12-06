<?php

declare(strict_types=1);

namespace Database\Seeders;

use App\Enums\CategorizableType;
use App\Models\Categorizable;
use App\Models\Category;
use App\Models\Event;
use App\Models\Media;
use Illuminate\Database\Seeder;

class CategorySeeder extends Seeder
{
    public function run(): void
    {
        $definitions = [
            ['Worship', 'worship', 'Worship songs and gatherings', 'primary'],
            ['Prophetic', 'prophetic', 'Prophetic songs and words', 'secondary'],
            ['Prayer', 'prayer', 'Prayer and intercession', 'tertiary'],
            ['Teaching', 'teaching', 'Bible teaching and discipleship', 'primary'],
            ['Deep Chants', 'deep-chants', 'Deep, contemplative chants', 'secondary'],
            ['Worship Night', 'worship-night', 'Evening worship events', 'primary'],
            ['Conference', 'conference', 'Conferences and gatherings', 'secondary'],
        ];

        $categories = [];
        foreach ($definitions as [$name, $slug, $description, $color]) {
            $categories[$slug] = Category::query()->firstOrCreate(
                ['slug' => $slug],
                ['name' => $name, 'description' => $description, 'color_token' => $color],
            );
        }

        $assignments = [
            [CategorizableType::Media, 'My Desire', ['worship', 'prophetic']],
            [CategorizableType::Media, 'One Sound', ['deep-chants', 'worship']],
            [CategorizableType::Media, 'Come Oh Spirit', ['worship', 'prayer']],
            [CategorizableType::Media, 'Take Me Deeper', ['deep-chants', 'worship']],
        ];

        foreach ($assignments as [$type, $title, $slugs]) {
            $media = Media::query()->where('title', $title)->first();
            if ($media === null) {
                continue;
            }
            foreach ($slugs as $slug) {
                Categorizable::query()->firstOrCreate([
                    'category_id' => $categories[$slug]->getKey(),
                    'categorizable_type' => $type,
                    'categorizable_id' => $media->getKey(),
                ]);
            }
        }

        foreach (Event::query()->get() as $event) {
            $slug = str_contains(strtolower($event->name), 'night') ? 'worship-night' : 'conference';
            Categorizable::query()->firstOrCreate([
                'category_id' => $categories[$slug]->getKey(),
                'categorizable_type' => CategorizableType::Event,
                'categorizable_id' => $event->getKey(),
            ]);
        }
    }
}
