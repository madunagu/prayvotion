<?php

declare(strict_types=1);

namespace Database\Seeders;

use App\Enums\PublicationStatus;
use App\Models\Devotional;
use App\Models\DevotionalPrayerPoint;
use App\Models\DevotionalScriptureReference;
use App\Models\Event;
use App\Models\ScriptureReference;
use App\Models\User;
use App\Models\WrittenPost;
use Illuminate\Database\Seeder;

/** Development-only public timeline content (posts, devotionals, events). */
class TimelineContentSeeder extends Seeder
{
    public function run(): void
    {
        $author = User::query()->firstOrCreate(
            ['email' => 'editor@example.com'],
            [
                'name' => 'Editor',
                'password' => bcrypt('password123'),
                'is_active' => true,
            ],
        );

        $post = WrittenPost::query()->firstOrCreate(
            ['title' => 'A morning of worship and community'],
            [
                'author_id' => $author->getKey(),
                'body' => "We gathered before sunrise to sing, pray and listen to the word together.\n\nThe room was full of gratitude, and we were reminded that worship is not only a song but a way of living.\n\nSwipe through the images to see moments from the gathering.",
                'excerpt' => 'Moments and reflections from our sunrise worship gathering.',
                'publication_status' => PublicationStatus::Published,
                'published_at' => now()->subHours(3),
            ],
        );
        foreach ([
            ['/demo/worship-1.svg', 'The congregation gathered in worship', 'Worshippers with raised hands under warm light'],
            ['/demo/worship-2.svg', 'Prayer and scripture', 'Illustration of prayer lines and scripture'],
        ] as $index => [$url, $caption, $alt]) {
            $post->images()->firstOrCreate(
                ['sequence' => $index + 1],
                ['image_url' => $url, 'caption' => $caption, 'alt_text' => $alt],
            );
        }

        $devotional = Devotional::query()->firstOrCreate(
            ['title' => 'Seeking the Lord in the morning'],
            [
                'author_id' => $author->getKey(),
                'summary' => 'A themed devotional with prayer points and connected scriptures.',
                'body' => 'Begin the day by turning your heart toward the Lord. Let these prayer points guide you.',
                'image_url' => '/demo/worship-2.svg',
                'publication_status' => PublicationStatus::Published,
                'published_at' => now()->subHours(1),
            ],
        );

        $scriptures = [
            ['Psalm', 5, 3, 'O LORD, in the morning thou shalt hear my voice.', 'theme'],
            ['Lamentations', 3, 22, 'It is of the LORD’s mercies that we are not cut off.', 'point'],
            ['Philippians', 4, 6, 'Be careful for nothing; but in every thing by prayer and supplication...', 'point'],
        ];
        $refs = [];
        foreach ($scriptures as [$book, $chapter, $verse, $text, $kind]) {
            $ref = ScriptureReference::query()->firstOrCreate(
                ['book' => $book, 'chapter' => $chapter, 'verse_start' => $verse],
                ['translation' => 'KJV', 'text' => $text],
            );
            $refs[] = $ref;
        }

        if ($devotional->prayerPoints()->count() === 0) {
            $points = [
                ['Give thanks for the mercy of a new morning', $refs[1]],
                ['Ask the Lord for a listening heart', $refs[0]],
                ['Bring every worry to God in prayer', $refs[2]],
            ];
            foreach ($points as $index => [$body, $ref]) {
                $point = DevotionalPrayerPoint::query()->create([
                    'devotional_id' => $devotional->getKey(),
                    'sequence' => $index + 1,
                    'title' => 'Prayer point '.($index + 1),
                    'body' => $body,
                ]);
                DevotionalScriptureReference::query()->create([
                    'devotional_id' => $devotional->getKey(),
                    'scripture_reference_id' => $ref->getKey(),
                    'prayer_point_id' => $point->getKey(),
                    'relation' => 'prayer_point',
                    'context' => 'Read and pray this scripture with the prayer point.',
                ]);
            }
            // Theme scripture reference (Psalm 5:3) linked at devotional level.
            DevotionalScriptureReference::query()->firstOrCreate([
                'devotional_id' => $devotional->getKey(),
                'scripture_reference_id' => $refs[0]->getKey(),
                'relation' => 'theme',
            ], ['context' => 'Theme verse for the devotional.']);
        }

        Event::query()->firstOrCreate(
            ['name' => 'Sunday Worship Gathering'],
            [
                'description' => 'Live worship, prayer and teaching.',
                'starts_at' => now()->addDays(2)->setTime(10, 0),
                'ends_at' => now()->addDays(2)->setTime(13, 0),
            ],
        );
    }
}
