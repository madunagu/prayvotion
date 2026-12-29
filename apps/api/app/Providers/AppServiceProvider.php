<?php

declare(strict_types=1);

namespace App\Providers;

use App\Domain\Media\Contracts\FfprobeInspector;
use App\Domain\Media\Contracts\PreviewGifGenerator;
use App\Domain\Media\Services\FakePreviewGifGenerator;
use App\Domain\Media\Services\FfmpegPreviewGifGenerator;
use App\Domain\Media\Services\FfmpegProbeInspector;
use App\Domain\Media\Services\HlsPackager;
use App\Domain\Media\Services\MediaValidator;
use App\Domain\Search\Adapters\FakeSearchIndex;
use App\Domain\Search\Contracts\SearchIndex;
use App\Domain\Transcription\Contracts\Transcriber;
use App\Domain\Transcription\Services\FakeTranscriber;
use App\Domain\Transcription\Services\WhisperTranscriber;
use App\Domain\Uploads\Adapters\FakeStorageAdapter;
use App\Domain\Uploads\Adapters\LocalObjectStorageAdapter;
use App\Domain\Uploads\Adapters\S3StorageAdapter;
use App\Domain\Uploads\Contracts\StorageAdapter;
use App\Enums\Permission;
use App\Models\Media;
use App\Models\MediaSubmission;
use App\Models\Playlist;
use App\Models\User;
use App\Policies\MediaPolicy;
use App\Policies\PlaylistPolicy;
use App\Policies\SubmissionPolicy;
use App\Policies\UserPolicy;
use Aws\S3\S3Client;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    protected $policies = [
        User::class => UserPolicy::class,
        Media::class => MediaPolicy::class,
        MediaSubmission::class => SubmissionPolicy::class,
        Playlist::class => PlaylistPolicy::class,
    ];

    public function register(): void
    {
        $this->app->singleton(StorageAdapter::class, static function ($app): StorageAdapter {
            if (config('uploads.storage_adapter') === 'local') {
                return new LocalObjectStorageAdapter(
                    secret: (string) config('app.key'),
                    publicBase: (string) config('dev_media.public_base', config('app.url', 'http://127.0.0.1:8000')),
                );
            }
            if (config('uploads.storage_adapter') !== 's3') {
                return new FakeStorageAdapter;
            }

            return new S3StorageAdapter(
                new S3Client([
                    'version' => 'latest',
                    'region' => config('filesystems.disks.s3.region', 'us-east-1'),
                    'endpoint' => config('filesystems.disks.s3.endpoint'),
                    'use_path_style_endpoint' => (bool) config('filesystems.disks.s3.use_path_style_endpoint', true),
                    'credentials' => [
                        'key' => config('filesystems.disks.s3.key'),
                        'secret' => config('filesystems.disks.s3.secret'),
                    ],
                ]),
                (string) config('filesystems.disks.s3.bucket'),
            );
        });

        // Media-processing workhorses are bound behind interfaces so production
        // workers can replace the fakes without touching domain logic.
        $this->app->singleton(LocalObjectStorageAdapter::class, static fn (): LocalObjectStorageAdapter => new LocalObjectStorageAdapter(
            secret: (string) config('app.key'),
            publicBase: (string) config('dev_media.public_base', config('app.url', 'http://127.0.0.1:8000')),
        ));

        $this->app->singleton(SearchIndex::class, static fn (): SearchIndex => new FakeSearchIndex(
            persist: (bool) config('search.fake_persist', false),
        ));
        // Real ffprobe by default (FFPROBE_PATH); tests bind the fake
        // explicitly when they register ProbeResults.
        $this->app->bind(FfprobeInspector::class, static function ($app): FfprobeInspector {
            return new FfmpegProbeInspector(
                $app->make(StorageAdapter::class),
                (string) config('media.ffprobe_path', 'ffprobe'),
            );
        });
        $this->app->singleton(HlsPackager::class, static fn ($app): HlsPackager => new HlsPackager(
            $app->make(StorageAdapter::class),
            (string) config('media.ffmpeg_path', 'ffmpeg'),
        ));
        $this->app->bind(
            PreviewGifGenerator::class,
            config('media.preview_gif_driver') === 'fake'
                ? FakePreviewGifGenerator::class
                : FfmpegPreviewGifGenerator::class,
        );
        $this->app->bind(Transcriber::class, static function ($app): Transcriber {
            if (config('media.transcription_driver') === 'fake') {
                return new FakeTranscriber;
            }

            return new WhisperTranscriber(
                whisperCmd: config('media.whisper_cmd'),
                modelName: (string) config('media.whisper_model', 'faster-whisper'),
                modelVersion: (string) config('media.whisper_model_version', 'local'),
            );
        });
        $this->app->singleton(MediaValidator::class, static fn (): MediaValidator => new MediaValidator(
            maxDurationMs: 24 * 60 * 60 * 1000,
            maxSizeBytes: (int) config('uploads.max_file_size_bytes'),
            maxStreams: 20,
            maxDimension: 7680,
        ));
    }

    public function boot(): void
    {
        foreach ($this->policies as $model => $policy) {
            Gate::policy($model, $policy);
        }

        // Use hasPermissionTo() rather than can(): can() re-enters Gate and would
        // recurse for gates whose ability name matches a permission name.
        Gate::define('assign.roles', static fn (User $user): bool => $user->hasPermissionTo(Permission::AssignRoles->value));

        Gate::define('view.audit.logs', static fn (User $user): bool => $user->hasPermissionTo(Permission::ManageSystem->value));

        Gate::define('manage.catalogue', static fn (User $user): bool => $user->hasPermissionTo(Permission::ManageCatalogue->value));
    }
}
