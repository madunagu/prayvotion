<?php

declare(strict_types=1);

namespace App\Domain\DevMedia\Services;

/** Server-side catalogue of allowed local dev files. Never accepts client paths. */
final class LocalDevMediaCatalog
{
    private readonly string $secret;

    public function __construct(?string $secret = null)
    {
        $this->secret = $secret ?? (string) config('dev_media.token', '');
    }

    /** @return list<array{id: string, path: string, name: string, stem: string, lrc_path: ?string, token: string}> */
    public function tracks(): array
    {
        $lrcByStem = [];
        foreach ((array) config('dev_media.lrc_dirs', []) as $dir) {
            foreach (glob(rtrim((string) $dir, '/').'/*.lrc') ?: [] as $path) {
                $lrcByStem[strtolower(pathinfo($path, PATHINFO_FILENAME))] = $path;
            }
        }

        $tracks = [];
        foreach ((array) config('dev_media.audio_dirs', []) as $dir) {
            foreach (glob(rtrim((string) $dir, '/').'/*.{mp3,m4a,wav,ogg}', GLOB_BRACE) ?: [] as $path) {
                $stem = pathinfo($path, PATHINFO_FILENAME);
                $key = strtolower($stem);
                $tracks[$key] = [
                    'id' => $key,
                    'path' => $path,
                    'name' => $stem,
                    'stem' => $stem,
                    'lrc_path' => $lrcByStem[$key] ?? null,
                    'token' => hash_hmac('sha256', $key, $this->secret),
                ];
            }
        }

        return array_values($tracks);
    }

    public function findByToken(string $token): ?array
    {
        foreach ($this->tracks() as $track) {
            if (hash_equals($track['token'], $token)) {
                return $track;
            }
        }

        return null;
    }
}
