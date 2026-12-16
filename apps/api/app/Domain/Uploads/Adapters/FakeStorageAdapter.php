<?php

declare(strict_types=1);

namespace App\Domain\Uploads\Adapters;

use App\Domain\Uploads\Contracts\StorageAdapter;

/**
 * In-memory adapter for tests/dev. It simulates object storage semantics without a
 * real S3 provider. Bytes are never accepted here by the app (Flutter uploads
 * directly to storage); completion relies on a registered object size/checksum.
 */
final class FakeStorageAdapter implements StorageAdapter
{
    /** @var array<string, array{size: int, checksum: string, upload_id: string, parts: array<int, string>, contents: string}> */
    private array $objects = [];

    /**
     * Test helper: register a completed object with the given size/checksum so
     * completion verification can be exercised deterministically.
     */
    public function seedObject(string $objectKey, int $size, string $checksum): void
    {
        $this->objects[$objectKey] = [
            'size' => $size,
            'checksum' => $checksum,
            'upload_id' => 'fake-upload',
            'parts' => [],
            'contents' => '',
        ];
    }

    public function createMultipartUpload(string $objectKey, string $mimeType): string
    {
        $this->objects[$objectKey] ??= [
            'size' => 0,
            'checksum' => '',
            'upload_id' => 'fake-upload',
            'parts' => [],
            'contents' => '',
        ];

        return 'fake-upload-'.sha1($objectKey);
    }

    public function presignUploadParts(string $objectKey, string $uploadId, array $partNumbers, int $ttlSeconds): array
    {
        $urls = [];
        foreach ($partNumbers as $number) {
            $urls[$number] = "https://storage.invalid/{$objectKey}?part={$number}&uploadId={$uploadId}&expires={$ttlSeconds}";
        }

        return $urls;
    }

    public function completeMultipartUpload(string $objectKey, string $uploadId, array $parts): string
    {
        $checksums = array_column($parts, 'etag');
        $checksum = hash('sha256', implode('', $checksums));
        $this->objects[$objectKey]['checksum'] = $checksum;

        return $checksum;
    }

    public function abortMultipartUpload(string $objectKey, string $uploadId, array $partNumbers = []): void
    {
        unset($this->objects[$objectKey]);
    }

    public function listParts(string $objectKey, string $uploadId): array
    {
        $object = $this->objects[$objectKey] ?? null;
        $parts = $object['parts'] ?? [];

        return array_map(
            static fn (int $number, string $etag): array => [
                'part_number' => $number,
                'etag' => $etag,
            ],
            array_keys($parts),
            array_values($parts),
        );
    }

    public function headObject(string $objectKey): array
    {
        $object = $this->objects[$objectKey] ?? null;

        return [
            'size' => $object['size'] ?? 0,
            'checksum' => $object['checksum'] ?? null,
        ];
    }

    public function presignDownload(string $objectKey, int $ttlSeconds): string
    {
        return "https://storage.invalid/{$objectKey}?download&expires={$ttlSeconds}";
    }

    public function deleteObject(string $objectKey): void
    {
        unset($this->objects[$objectKey]);
    }

    public function putObjectFromFile(string $objectKey, string $localPath, string $mimeType): array
    {
        $contents = file_get_contents($localPath);
        if ($contents === false) {
            throw new \RuntimeException("Cannot read local file for upload: {$localPath}");
        }

        $checksum = hash('sha256', $contents);
        $this->objects[$objectKey] = [
            'size' => strlen($contents),
            'checksum' => $checksum,
            'upload_id' => 'fake-upload',
            'parts' => [],
            'contents' => $contents,
        ];

        return ['size' => strlen($contents), 'checksum' => $checksum];
    }

    public function downloadToFile(string $objectKey, string $localPath): void
    {
        if (! isset($this->objects[$objectKey])) {
            throw new \RuntimeException("Object not found: {$objectKey}");
        }

        $dir = dirname($localPath);
        if (! is_dir($dir)) {
            mkdir($dir, 0755, true);
        }
        file_put_contents($localPath, $this->objects[$objectKey]['contents']);
    }
}
