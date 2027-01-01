<?php

declare(strict_types=1);

use App\Http\Controllers\Api\V1\Admin\CommentModerationController;
use App\Http\Controllers\Api\V1\Admin\ContentController as AdminContentController;
use App\Http\Controllers\Api\V1\Admin\DashboardController as AdminDashboardController;
use App\Http\Controllers\Api\V1\Admin\ModerationController as AdminModerationController;
use App\Http\Controllers\Api\V1\Admin\ReviewController as AdminReviewController;
use App\Http\Controllers\Api\V1\Admin\UserController as AdminUserController;
use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\BrowseController;
use App\Http\Controllers\Api\V1\CatalogueController;
use App\Http\Controllers\Api\V1\CategoryController;
use App\Http\Controllers\Api\V1\CommentController;
use App\Http\Controllers\Api\V1\CommentReactionController;
use App\Http\Controllers\Api\V1\ContentController;
use App\Http\Controllers\Api\V1\DownloadController;
use App\Http\Controllers\Api\V1\EngagementController;
use App\Http\Controllers\Api\V1\EventAttendanceController;
use App\Http\Controllers\Api\V1\HomeController;
use App\Http\Controllers\Api\V1\LibraryController;
use App\Http\Controllers\Api\V1\LocalDevMediaController;
use App\Http\Controllers\Api\V1\LocalObjectStorageController;
use App\Http\Controllers\Api\V1\MediaCascadeController;
use App\Http\Controllers\Api\V1\MediaController;
use App\Http\Controllers\Api\V1\MediaLinkController;
use App\Http\Controllers\Api\V1\MetricsController;
use App\Http\Controllers\Api\V1\MinisterProfileController;
use App\Http\Controllers\Api\V1\PeopleHierarchyController;
use App\Http\Controllers\Api\V1\PlaybackController;
use App\Http\Controllers\Api\V1\PlaylistController;
use App\Http\Controllers\Api\V1\SearchController;
use App\Http\Controllers\Api\V1\SubmissionController;
use App\Http\Controllers\Api\V1\TranscriptController;
use App\Http\Controllers\Api\V1\UploadController;
use App\Http\Middleware\ResolveApiUser;
use Illuminate\Support\Facades\Route;

Route::middleware(['request.id', ResolveApiUser::class])->prefix('v1')->group(function (): void {
    Route::get('/dev-media/{token}', LocalDevMediaController::class)->where('token', '[A-Za-z0-9_-]+');
    Route::put('/dev-objects/parts', [LocalObjectStorageController::class, 'storePart']);
    Route::get('/dev-objects/download', [LocalObjectStorageController::class, 'download']);
    Route::get('/metrics', MetricsController::class);
    Route::get('/search', SearchController::class)->middleware('throttle:30,1');
    Route::get('/posts', [ContentController::class, 'posts']);
    Route::get('/posts/{post}', [ContentController::class, 'post'])->whereUlid('post');
    Route::get('/devotionals', [ContentController::class, 'devotionals']);
    Route::get('/devotionals/{devotional}', [ContentController::class, 'devotional'])->whereUlid('devotional');
    Route::get('/scriptures', [ContentController::class, 'scriptures']);

    Route::get('/categories', [CategoryController::class, 'index']);
    Route::get('/media', [BrowseController::class, 'media']);
    Route::get('/events', [BrowseController::class, 'events']);
    Route::get('/events/{event}', [BrowseController::class, 'event'])->whereUlid('event');
    Route::get('/comments/{comment}/reactions', [CommentReactionController::class, 'show'])->whereUlid('comment');

    // Comments on public content (read public, write authenticated).
    Route::get('/comments', [CommentController::class, 'index']);
    Route::get('/comments/{comment}/replies', [CommentController::class, 'replies'])->whereUlid('comment');

    Route::get('/health', fn () => response()->json([
        'status' => 'ok',
        'timestamp' => now()->utc()->toISOString(),
    ]));

    Route::post('/auth/register', [AuthController::class, 'register']);
    Route::post('/auth/login', [AuthController::class, 'login'])->middleware('throttle:6,1');

    // Catalogue reads are public; mutations are guarded by manage.catalogue below.
    Route::prefix('catalogue')->group(function (): void {
        Route::get('/{type}', [CatalogueController::class, 'index']);
        Route::get('/{type}/duplicates', [CatalogueController::class, 'duplicates'])->middleware('auth:sanctum');
        Route::get('/artists/{artist}/profile', MinisterProfileController::class)->whereUlid('artist');
        Route::get('/{type}/{id}', [CatalogueController::class, 'show']);

        Route::middleware('auth:sanctum')->group(function (): void {
            Route::post('/{type}', [CatalogueController::class, 'store']);
            Route::patch('/{type}/{id}', [CatalogueController::class, 'update']);
            Route::post('/{type}/{id}/aliases', [CatalogueController::class, 'storeAlias']);
            Route::delete('/{type}/{id}/aliases/{alias}', [CatalogueController::class, 'destroyAlias']);
        });
    });

    // One logical media entity; privacy enforced by MediaPolicy.
    Route::get('/media/{media}', [MediaController::class, 'show'])->whereUlid('media');
    Route::get('/media/{media}/transcript', [TranscriptController::class, 'show'])->whereUlid('media')->middleware('auth:sanctum');
    Route::get('/media/{media}/playback', [PlaybackController::class, 'show'])->whereUlid('media');
    Route::get('/media/{media}/download', [DownloadController::class, 'show'])->whereUlid('media')->middleware('auth:sanctum');
    Route::get('/media/{media}/cascade', MediaCascadeController::class)->whereUlid('media')->middleware('auth:sanctum');
    Route::get('/me/media', [MediaController::class, 'mine'])->middleware('auth:sanctum');

    Route::middleware('auth:sanctum')->group(function (): void {
        Route::get('/events/attending', [BrowseController::class, 'attending']);
        Route::post('/auth/logout', [AuthController::class, 'logout']);
        Route::get('/me', [AuthController::class, 'me']);

        Route::get('/events/{event}/attendance', [EventAttendanceController::class, 'show'])->whereUlid('event');
        Route::post('/events/{event}/attendance', [EventAttendanceController::class, 'join'])->whereUlid('event');
        Route::delete('/events/{event}/attendance', [EventAttendanceController::class, 'leave'])->whereUlid('event');

        Route::post('/comments/{comment}/reactions', [CommentReactionController::class, 'set'])->whereUlid('comment');
        Route::delete('/comments/{comment}/reactions', [CommentReactionController::class, 'remove'])->whereUlid('comment');

        Route::post('/categories/{category}/attach', [CategoryController::class, 'attach']);
        Route::delete('/categories/{category}/detach', [CategoryController::class, 'detach']);

        Route::post('/comments', [CommentController::class, 'store'])->middleware('throttle:20,1');
        Route::patch('/comments/{comment}', [CommentController::class, 'update'])->whereUlid('comment');
        Route::delete('/comments/{comment}', [CommentController::class, 'destroy'])->whereUlid('comment');

        // Upload orchestration: Laravel authorises and issues short-lived signed
        // URLs; file bytes go directly to private object storage.
        Route::get('/uploads', [UploadController::class, 'index']);
        Route::post('/uploads', [UploadController::class, 'store'])->middleware('throttle:20,1');
        Route::get('/uploads/{upload}', [UploadController::class, 'show'])->whereUlid('upload');
        Route::get('/uploads/{upload}/state', [UploadController::class, 'state'])->whereUlid('upload');
        Route::post('/uploads/{upload}/sign', [UploadController::class, 'sign'])->whereUlid('upload');
        Route::post('/uploads/{upload}/complete', [UploadController::class, 'complete'])->whereUlid('upload');
        Route::post('/uploads/{upload}/process', [UploadController::class, 'process'])->whereUlid('upload');
        Route::post('/uploads/{upload}/preview', [UploadController::class, 'preview'])->whereUlid('upload');
        Route::delete('/uploads/{upload}', [UploadController::class, 'destroy'])->whereUlid('upload');

        // Personalised home feed (paginated, explainable).
        Route::get('/home', [HomeController::class, 'index']);
        Route::get('/timeline', [HomeController::class, 'index']);

        // Content reporting (any authenticated user; processed by admins).
        Route::post('/reports', [AdminModerationController::class, 'report'])->middleware('throttle:10,1');

        // Playlists and library activity.
        Route::get('/playlists', [PlaylistController::class, 'index']);
        Route::post('/playlists', [PlaylistController::class, 'store']);
        Route::get('/playlists/{playlist}', [PlaylistController::class, 'show'])->whereUlid('playlist');
        Route::patch('/playlists/{playlist}', [PlaylistController::class, 'update'])->whereUlid('playlist');
        Route::delete('/playlists/{playlist}', [PlaylistController::class, 'destroy'])->whereUlid('playlist');
        Route::post('/playlists/{playlist}/items', [PlaylistController::class, 'addItem'])->whereUlid('playlist');
        Route::delete('/playlists/{playlist}/items/{item}', [PlaylistController::class, 'removeItem'])->whereUlid('playlist');
        Route::post('/playlists/{playlist}/reorder', [PlaylistController::class, 'reorder'])->whereUlid('playlist');

        Route::get('/library/likes', [LibraryController::class, 'likes']);
        Route::post('/library/likes', [LibraryController::class, 'like']);
        Route::delete('/library/likes/{mediaId}', [LibraryController::class, 'unlike']);

        // Unified likes + view counts for media, events, posts, devotionals.
        Route::post('/engagement/{type}/{id}/like', [EngagementController::class, 'toggleLike'])
            ->whereIn('type', ['media', 'event', 'post', 'devotional'])->whereUlid('id');
        Route::post('/engagement/{type}/{id}/view', [EngagementController::class, 'recordView'])
            ->whereIn('type', ['media', 'event', 'post', 'devotional'])->whereUlid('id');
        Route::get('/library/follows', [LibraryController::class, 'follows']);
        Route::post('/library/follows', [LibraryController::class, 'follow']);
        Route::delete('/library/follows/{type}/{entityId}', [LibraryController::class, 'unfollow']);
        Route::get('/library/history', [LibraryController::class, 'history']);
        Route::post('/library/history', [LibraryController::class, 'recordPlay']);
        Route::delete('/library/history', [LibraryController::class, 'clearHistory']);

        // Submissions: owner workflow. Approval state is never client-settable.
        Route::get('/submissions', [SubmissionController::class, 'index']);
        Route::post('/submissions', [SubmissionController::class, 'store'])->middleware('throttle:20,1');
        Route::get('/submissions/{submission}', [SubmissionController::class, 'show'])->whereUlid('submission');
        Route::patch('/submissions/{submission}', [SubmissionController::class, 'update'])->whereUlid('submission');
        Route::post('/submissions/{submission}/submit', [SubmissionController::class, 'submit'])->whereUlid('submission');
        Route::post('/submissions/{submission}/withdraw', [SubmissionController::class, 'withdraw'])->whereUlid('submission');

        Route::post('/media/{media}/links/{relation}', [MediaLinkController::class, 'attach'])->whereUlid('media');
        Route::delete('/media/{media}/links/{relation}/{entityId}', [MediaLinkController::class, 'detach'])->whereUlid('media');
        Route::put('/media/{media}/artists/order', [PeopleHierarchyController::class, 'setMediaArtists'])->whereUlid('media');
        Route::put('/events/{event}/artists/order', [PeopleHierarchyController::class, 'setEventArtists'])->whereUlid('event');
        Route::delete('/events/{event}/artists/{artist}', [PeopleHierarchyController::class, 'detachEventArtist'])->whereUlid('event')->whereUlid('artist');
        Route::put('/organisations/{organisation}/artists/order', [PeopleHierarchyController::class, 'setOrganisationTeam'])->whereUlid('organisation');
        Route::delete('/organisations/{organisation}/artists/{artist}', [PeopleHierarchyController::class, 'detachTeamMember'])->whereUlid('organisation')->whereUlid('artist');

        Route::prefix('admin')->group(function (): void {
            Route::get('/dashboard', AdminDashboardController::class);
            Route::get('/content/posts', [AdminContentController::class, 'posts']);
            Route::post('/content/posts', [AdminContentController::class, 'storePost']);
            Route::get('/content/posts/{id}', [AdminContentController::class, 'showPost']);
            Route::put('/content/posts/{id}', [AdminContentController::class, 'updatePost']);
            Route::delete('/content/posts/{id}', [AdminContentController::class, 'deletePost']);
            Route::get('/content/devotionals', [AdminContentController::class, 'devotionals']);
            Route::get('/content/tracks', [AdminContentController::class, 'tracks']);
            Route::get('/content/tracks/{id}', [AdminContentController::class, 'showTrack']);
            Route::get('/content/events', [AdminContentController::class, 'events']);
            Route::post('/content/events', [AdminContentController::class, 'storeEvent']);
            Route::get('/content/events/{id}', [AdminContentController::class, 'showEvent']);
            Route::put('/content/events/{id}', [AdminContentController::class, 'updateEvent']);
            Route::delete('/content/events/{id}', [AdminContentController::class, 'deleteEvent']);
            Route::post('/content/images/upload', [AdminContentController::class, 'uploadImage']);
            Route::get('/content/devotionals/{id}', [AdminContentController::class, 'showDevotional']);
            Route::post('/content/devotionals', [AdminContentController::class, 'storeDevotional']);
            Route::put('/content/devotionals/{id}', [AdminContentController::class, 'updateDevotional']);
            Route::delete('/content/devotionals/{id}', [AdminContentController::class, 'deleteDevotional']);
            Route::get('/content/playlists/{id}', [AdminContentController::class, 'showPlaylist']);
            Route::post('/content/playlists', [AdminContentController::class, 'storePlaylist']);
            Route::put('/content/playlists/{id}', [AdminContentController::class, 'updatePlaylist']);
            Route::delete('/content/playlists/{id}', [AdminContentController::class, 'deletePlaylist']);
            Route::get('/content/artists/{id}', [AdminContentController::class, 'showArtist']);
            Route::post('/content/artists', [AdminContentController::class, 'storeArtist']);
            Route::put('/content/artists/{id}', [AdminContentController::class, 'updateArtist']);
            Route::delete('/content/artists/{id}', [AdminContentController::class, 'deleteArtist']);
            Route::get('/content/comments/{id}', [AdminContentController::class, 'showComment']);
            Route::put('/content/comments/{id}', [AdminContentController::class, 'updateComment']);
            Route::delete('/content/comments/{id}', [AdminContentController::class, 'deleteComment']);
            Route::get('/content/playlists', [AdminContentController::class, 'playlists']);
            Route::get('/content/artists', [AdminContentController::class, 'artists']);
            Route::get('/content/categories', [AdminContentController::class, 'categories']);
            Route::get('/content/comments', [AdminContentController::class, 'comments']);
            Route::get('/content/organisations', [AdminContentController::class, 'organisations']);
            Route::post('/content/organisations', [AdminContentController::class, 'storeOrganisation']);
            Route::put('/content/organisations/{id}', [AdminContentController::class, 'updateOrganisation']);
            Route::delete('/content/organisations/{id}', [AdminContentController::class, 'deleteOrganisation']);
            Route::put('/content/tracks/{id}', [AdminContentController::class, 'updateTrack']);
            Route::delete('/content/tracks/{id}', [AdminContentController::class, 'deleteTrack']);
            // Review queue with approve/reject/revision (server-side guarded).
            Route::get('/reviews', [AdminReviewController::class, 'index']);
            Route::get('/reviews/{submission}', [AdminReviewController::class, 'show'])->whereUlid('submission');
            Route::post('/reviews/{submission}/approve', [AdminReviewController::class, 'approve'])->whereUlid('submission');
            Route::post('/reviews/{submission}/reject', [AdminReviewController::class, 'reject'])->whereUlid('submission');
            Route::post('/reviews/{submission}/request-revision', [AdminReviewController::class, 'requestRevision'])->whereUlid('submission');

            Route::get('/users', [AdminUserController::class, 'index']);
            Route::get('/users/{user}', [AdminUserController::class, 'show'])->whereUlid('user');
            Route::put('/users/{user}', [AdminUserController::class, 'update'])->whereUlid('user');
            Route::post('/users/{user}/roles', [AdminUserController::class, 'assignRole'])->whereUlid('user');
            Route::delete('/users/{user}/roles/{role}', [AdminUserController::class, 'revokeRole'])->whereUlid('user');
            Route::post('/users/{user}/deactivate', [AdminUserController::class, 'deactivate'])->whereUlid('user');
            Route::get('/audit-logs', [AdminUserController::class, 'auditLogs']);

            Route::get('/comments', [CommentModerationController::class, 'index']);
            Route::post('/comments/{comment}/hide', [CommentModerationController::class, 'hide'])->whereUlid('comment');
            Route::post('/comments/{comment}/restore', [CommentModerationController::class, 'restore'])->whereUlid('comment');

            // Moderation, takedown, user reactivation, processing health & retry.
            Route::get('/reports', [AdminModerationController::class, 'reports']);
            Route::post('/reports/{report}/{action}', [AdminModerationController::class, 'resolveReport'])->whereUlid('report')->whereIn('action', ['resolve', 'dismiss']);
            Route::post('/media/{media}/takedown', [AdminModerationController::class, 'takedown'])->whereUlid('media');
            Route::post('/users/{user}/reactivate', [AdminModerationController::class, 'reactivateUser'])->whereUlid('user');
            Route::get('/processing/health', [AdminModerationController::class, 'processingHealth']);
            Route::get('/processing/failed', [AdminModerationController::class, 'failedProcessing']);
            Route::post('/processing/{stage}/retry', [AdminModerationController::class, 'retryProcessing'])->whereUlid('stage');
        });
    });
});
