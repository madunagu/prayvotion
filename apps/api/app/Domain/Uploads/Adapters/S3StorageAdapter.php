<?php

declare(strict_types=1);

namespace App\Domain\Uploads\Adapters;

use App\Domain\Uploads\Contracts\StorageAdapter;
use Aws\S3\S3Client;

/** Production adapter: private bucket, short-lived signed URLs, opaque keys. */
final class S3StorageAdapter implements StorageAdapter
{
    public function __construct(
        private readonly S3Client $client,
        private readonly string $bucket,
    ) {}

    public function createMultipartUpload(string $objectKey, string $mimeType): string
    {
        $result = $this->client->createMultipartUpload([
            'Bucket' => $this->bucket,
            'Key' => $objectKey,
            'ContentType' => $mimeType,
            'ServerSideEncryption' => 'AES256',
        ]);

        return (string) $result['UploadId'];
    }

    public function presignUploadParts(string $objectKey, string $uploadId, array $partNumbers, int $ttlSeconds): array
    {
        $urls = [];
        foreach ($partNumbers as $number) {
            $command = $this->client->getCommand('UploadPart', [
                'Bucket' => $this->bucket,
                'Key' => $objectKey,
                'UploadId' => $uploadId,
                'PartNumber' => $number,
            ]);
            $urls[$number] = (string) $this->client->createPresignedRequest($command, "+{$ttlSeconds} seconds")->getUri();
        }

        return $urls;
    }

    public function completeMultipartUpload(string $objectKey, string $uploadId, array $parts): string
    {
        $result = $this->client->completeMultipartUpload([
            'Bucket' => $this->bucket,
            'Key' => $objectKey,
            'UploadId' => $uploadId,
            'MultipartUpload' => ['Parts' => array_map(
                static fn (array $part): array => [
                    'PartNumber' => $part['part_number'],
                    'ETag' => $part['etag'],
                ],
                $parts,
            )],
        ]);

        // Multipart ETag is provider-dependent and is NOT a whole-file MD5; store
        // it as a provider identifier, not as a trusted content checksum.
        return (string) ($result['ETag'] ?? '');
    }

    public function abortMultipartUpload(string $objectKey, string $uploadId, array $partNumbers = []): void
    {
        $this->client->abortMultipartUpload([
            'Bucket' => $this->bucket,
            'Key' => $objectKey,
            'UploadId' => $uploadId,
        ]);
    }

    public function headObject(string $objectKey): array
    {
        $result = $this->client->headObject(['Bucket' => $this->bucket, 'Key' => $objectKey]);

        return [
            'size' => (int) ($result['ContentLength'] ?? 0),
            'checksum' => $result['ChecksumSHA256'] ?? $result['ETag'] ?? null,
        ];
    }

    public function presignDownload(string $objectKey, int $ttlSeconds): string
    {
        $command = $this->client->getCommand('GetObject', [
            'Bucket' => $this->bucket,
            'Key' => $objectKey,
        ]);

        return (string) $this->client->createPresignedRequest($command, "+{$ttlSeconds} seconds")->getUri();
    }

    public function deleteObject(string $objectKey): void
    {
        $this->client->deleteObject(['Bucket' => $this->bucket, 'Key' => $objectKey]);
    }
}
