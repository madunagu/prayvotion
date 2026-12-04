<?php

declare(strict_types=1);

return [
    // Self-hosted Meilisearch Community Edition. Key stays server-side only.
    'driver' => env('SEARCH_DRIVER', 'fake'), // fake | meilisearch
    // Dev fake index persists to a JSON file so it survives separate HTTP requests.
    'fake_persist' => env('SEARCH_FAKE_PERSIST', false),
    'host' => env('MEILISEARCH_HOST', 'http://127.0.0.1:7700'),
    'key' => env('MEILISEARCH_KEY'),

    'indexes' => [
        'media' => 'prayvotion_media',
        'transcript_segments' => 'prayvotion_transcript_segments',
        'ministers' => 'prayvotion_ministers',
        'events' => 'prayvotion_events',
        'organisations' => 'prayvotion_organisations',
        'locations' => 'prayvotion_locations',
    ],

    'max_query_length' => (int) env('SEARCH_MAX_QUERY_LENGTH', 200),
    'max_results' => (int) env('SEARCH_MAX_RESULTS', 50),
    'excerpt_chars' => 160,

    // Conservative: built-in typo tolerance + curated aliases/prefix. No n-grams
    // or semantic retrieval in v1 (plan §10.3).
    'typo_tolerance' => true,
    'phonetic_enabled' => env('SEARCH_PHONETIC_ENABLED', true),
    'phonetic_min_length' => 5,
];
