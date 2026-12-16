<?php

declare(strict_types=1);

namespace App\Domain\Uploads\Adapters;

use App\Domain\Uploads\Contracts\StorageAdapter;
use Illuminate\Support\Facades\File;
use RuntimeException;

/**
 * Local filesystem object storage for development. Presigned URLs point at the
 * Laravel dev-object endpoints; bytes still bypass ordinary API handlers via
 * direct PUT/GET requests to storage endpoints. Production uses S3.
 */
final class LocalObjectStorageAdapter implements StorageAdapter
{
    public function __construct(
        private readonly string $secret,
        private readonly string $publicBase,
    ) {}

    private function root(): string
    {
        return storage_path('app/private-objects');
    }

    private function partsDir(string $uploadId): string
    {
        return $this->root().'/parts/'.preg_replace('/[^A-Za-z0-9_-]/', '', $uploadId);
    }

    private function objectPath(string $objectKey): string
    {
        $safe = ltrim(str_replace('\\', '/', $objectKey), '/');
        if (str_contains($safe, '..')) {
            throw new RuntimeException('Invalid object key.');
        }

        return $this->root().'/objects/'.$safe;
    }

    public function createMultipartUpload(string $objectKey, string $mimeType): string
    {
        $uploadId = bin2hex(random_bytes(16));
        if (! is_dir($this->partsDir($uploadId))) {
            mkdir($this->partsDir($uploadId), 0755, true);
        }

        return $uploadId;
    }

    public function presignUploadParts(string $objectKey, string $uploadId, array $partNumbers, int $ttlSeconds): array
    {
        $urls = [];
        $expires = time() + $ttlSeconds;
        foreach ($partNumbers as $number) {
            $params = [
                'key' => $objectKey,
                'upload_id' => $uploadId,
                'part' => $number,
                'expires' => $expires,
                'signature' => $this->sign('PUT', $objectKey, $uploadId, $number, $expires),
            ];
            $urls[$number] = rtrim($this->publicBase, '/').'/api/v1/dev-objects/parts?'.http_build_query($params);
        }

        return $urls;
    }

    public function completeMultipartUpload(string $objectKey, string $uploadId, array $parts): string
    {
        usort($parts, static fn (array $a, array $b): int => $a['part_number'] <=> $b['part_number']);
        $destination = $this->objectPath($objectKey);
        if (! is_dir(dirname($destination))) {
            mkdir(dirname($destination), 0755, true);
        }

        $out = fopen($destination, 'wb');
        if ($out === false) {
            throw new RuntimeException('Could not write completed object.');
        }
        foreach ($parts as $part) {
            $path = $this->partPath($uploadId, (int) $part['part_number']);
            if (! is_file($path)) {
                fclose($out);
                throw new RuntimeException('Missing uploaded part '.$part['part_number'].'.');
            }
            $in = fopen($path, 'rb');
            if ($in === false) {
                fclose($out);
                throw new RuntimeException('Could not read part '.$part['part_number'].'.');
            }
            stream_copy_to_stream($in, $out);
            fclose($in);
        }
        fclose($out);

        $checksum = hash_file('sha256', $destination) ?: '';

        return $checksum;
    }

    public function abortMultipartUpload(string $objectKey, string $uploadId, array $partNumbers = []): void
    {
        File::deleteDirectory($this->partsDir($uploadId));
    }

    public function listParts(string $objectKey, string $uploadId): array
    {
        $dir = $this->partsDir($uploadId);
        if (! is_dir($dir)) {
            return [];
        }

        $parts = [];
        foreach (glob($dir.'/*.part') ?: [] as $path) {
            $number = (int) pathinfo($path, PATHINFO_FILENAME);
            $parts[] = [
                'part_number' => $number,
                'etag' => '"'.(hash_file('sha256', $path) ?: '').'"',
            ];
        }
        usort($parts, static fn (array $a, array $b): int => $a['part_number'] <=> $b['part_number']);

        return $parts;
    }

    public function headObject(string $objectKey): array
    {
        $path = $this->objectPath($objectKey);
        if (! is_file($path)) {
            return ['size' => 0, 'checksum' => null];
        }

        return [
            'size' => (int) filesize($path),
            'checksum' => hash_file('sha256', $path) ?: null,
        ];
    }

    public function presignDownload(string $objectKey, int $ttlSeconds): string
    {
        $expires = time() + $ttlSeconds;
        $params = [
            'key' => $objectKey,
            'expires' => $expires,
            'signature' => $this->sign('GET', $objectKey, '', 0, $expires),
        ];

        return rtrim($this->publicBase, '/').'/api/v1/dev-objects/download?'.http_build_query($params);
    }

    public function deleteObject(string $objectKey): void
    {
        File::delete($this->objectPath($objectKey));
    }

    public function putObjectFromFile(string $objectKey, string $localPath, string $mimeType): array
    {
        $destination = $this->objectPath($objectKey);
        $dir = dirname($destination);
        if (! is_dir($dir)) {
            mkdir($dir, 0755, true);
        }
        if (! copy($localPath, $destination)) {
            throw new RuntimeException("Could not store object: {$objectKey}");
        }

        return $this->headObject($objectKey);
    }

    public function downloadToFile(string $objectKey, string $localPath): void
    {
        $source = $this->objectPath($objectKey);
        if (! is_file($source)) {
            throw new RuntimeException("Object not found: {$objectKey}");
        }
        $dir = dirname($localPath);
        if (! is_dir($dir)) {
            mkdir($dir, 0755, true);
        }
        if (! copy($source, $localPath)) {
            throw new RuntimeException("Could not download object: {$objectKey}");
        }
    }

    public function storePart(string $uploadId, int $partNumber, string $contents): string
    {
        $dir = $this->partsDir($uploadId);
        if (! is_dir($dir)) {
            mkdir($dir, 0755, true);
        }
        $path = $this->partPath($uploadId, $partNumber);
        if (file_put_contents($path, $contents) === false) {
            throw new RuntimeException('Could not store uploaded part.');
        }

        return '"'.hash('sha256', $contents).'"';
    }

    public function objectFilePath(string $objectKey): string
    {
        return $this->objectPath($objectKey);
    }

    public function verifySignature(string $method, string $key, string $uploadId, int $part, int $expires, string $signature): bool
    {
        if ($expires < time()) {
            return false;
        }

        return hash_equals($this->sign($method, $key, $uploadId, $part, $expires), $signature);
    }

    private function sign(string $method, string $key, string $uploadId, int $part, int $expires): string
    {
        return hash_hmac('sha256', implode("\n", [$method, $key, $uploadId, (string) $part, (string) $expires]), $this->secret);
    }

    private function partPath(string $uploadId, int $partNumber): string
    {
        return $this->partsDir($uploadId).'/'.str_pad((string) $partNumber, 6, '0', STR_PAD_LEFT).'.part';
    }
}
