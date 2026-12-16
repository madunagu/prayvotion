<?php

declare(strict_types=1);

namespace App\Domain\Uploads\Contracts;

/**
 * Abstraction over private S3-compatible object storage. The domain never calls a
 * vendor SDK directly. Only short-lived, method/object-scoped URLs are issued.
 */
interface StorageAdapter
{
    public function createMultipartUpload(string $objectKey, string $mimeType): string;

    /**
     * @param  list<int>  $partNumbers
     * @return array<int, string> part number => signed URL
     */
    public function presignUploadParts(string $objectKey, string $uploadId, array $partNumbers, int $ttlSeconds): array;

    /**
     * @param  list<array{part_number: int, etag: string}>  $parts
     * @return string committed object's checksum/ETag (provider-dependent)
     */
    public function completeMultipartUpload(string $objectKey, string $uploadId, array $parts): string;

    /** @param list<int> $partNumbers */
    public function abortMultipartUpload(string $objectKey, string $uploadId, array $partNumbers = []): void;

    /** @return list<array{part_number: int, etag: string}> */
    public function listParts(string $objectKey, string $uploadId): array;

    /** @return array{size: int, checksum: ?string} */
    public function headObject(string $objectKey): array;

    public function presignDownload(string $objectKey, int $ttlSeconds): string;

    public function deleteObject(string $objectKey): void;

    /**
     * Uploads a local file as an object (server-side derived assets such as
     * preview GIFs). Returns head info for the stored object.
     *
     * @return array{size: int, checksum: ?string}
     */
    public function putObjectFromFile(string $objectKey, string $localPath, string $mimeType): array;

    /** Downloads an object to a local file path (processing workers). */
    public function downloadToFile(string $objectKey, string $localPath): void;
}
