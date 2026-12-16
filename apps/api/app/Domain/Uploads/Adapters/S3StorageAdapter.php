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

    public function listParts(string $objectKey, string $uploadId): array
    {
        $parts = [];
        $marker = 0;
        do {
            $result = $this->client->listParts([
                'Bucket' => $this->bucket,
                'Key' => $objectKey,
                'UploadId' => $uploadId,
                'PartNumberMarker' => $marker,
            ]);
            foreach ($result['Parts'] ?? [] as $part) {
                $parts[] = [
                    'part_number' => (int) $part['PartNumber'],
                    'etag' => (string) $part['ETag'],
                ];
            }
            $marker = (int) ($result['NextPartNumberMarker'] ?? 0);
        } while (! empty($result['IsTruncated']));

        return $parts;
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

    public function putObjectFromFile(string $objectKey, string $localPath, string $mimeType): array
    {
        $body = fopen($localPath, 'rb');
        if ($body === false) {
            throw new \RuntimeException("Cannot read local file for upload: {$localPath}");
        }

        try {
            $this->client->putObject([
                'Bucket' => $this->bucket,
                'Key' => $objectKey,
                'Body' => $body,
                'ContentType' => $mimeType,
                'ServerSideEncryption' => 'AES256',
                'ChecksumSHA256' => base64_encode((string) hash_file('sha256', $localPath, true)),
            ]);
        } finally {
            fclose($body);
        }

        return [
            'size' => (int) filesize($localPath),
            'checksum' => hash_file('sha256', $localPath) ?: null,
        ];
    }

    public function downloadToFile(string $objectKey, string $localPath): void
    {
        $result = $this->client->getObject(['Bucket' => $this->bucket, 'Key' => $objectKey]);
        $stream = $result['Body'] ?? null;
        if ($stream === null) {
            throw new \RuntimeException("Object has no body: {$objectKey}");
        }

        $dir = dirname($localPath);
        if (! is_dir($dir)) {
            mkdir($dir, 0755, true);
        }
        $out = fopen($localPath, 'wb');
        if ($out === false) {
            throw new \RuntimeException("Cannot write download target: {$localPath}");
        }
        try {
            stream_copy_to_stream($stream, $out);
        } finally {
            fclose($out);
        }
    }
}
