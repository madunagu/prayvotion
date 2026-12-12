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
    /** @var array<string, array{size: int, checksum: string, upload_id: string, parts: array<int, string>}> */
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
        ];
    }

    public function createMultipartUpload(string $objectKey, string $mimeType): string
    {
        $this->objects[$objectKey] ??= [
            'size' => 0,
            'checksum' => '',
            'upload_id' => 'fake-upload',
            'parts' => [],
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
}
