<?php

declare(strict_types=1);

namespace Tests\Unit\Uploads;

use App\Domain\Uploads\Adapters\LocalObjectStorageAdapter;
use Illuminate\Support\Str;
use Tests\TestCase;

class LocalObjectStorageAdapterTest extends TestCase
{
    public function test_multipart_store_list_complete_and_head_round_trip(): void
    {
        $adapter = new LocalObjectStorageAdapter('test-secret', 'http://localhost');
        $key = 'tests/'.Str::uuid().'.bin';
        $uploadId = $adapter->createMultipartUpload($key, 'application/octet-stream');

        $etag1 = $adapter->storePart($uploadId, 1, 'hello ');
        $etag2 = $adapter->storePart($uploadId, 2, 'world');

        $listed = $adapter->listParts($key, $uploadId);
        $this->assertCount(2, $listed);
        $this->assertSame($etag1, $listed[0]['etag']);

        $checksum = $adapter->completeMultipartUpload($key, $uploadId, [
            ['part_number' => 2, 'etag' => $etag2],
            ['part_number' => 1, 'etag' => $etag1],
        ]);

        $head = $adapter->headObject($key);
        $this->assertSame(11, $head['size']);
        $this->assertSame(hash('sha256', 'hello world'), $head['checksum']);
        $this->assertSame($checksum, $head['checksum']);

        $adapter->abortMultipartUpload($key, $uploadId);
        $adapter->deleteObject($key);
        $this->assertSame(0, $adapter->headObject($key)['size']);
    }
}
