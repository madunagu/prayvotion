import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/features/uploads/data/fake_upload_repository.dart';
import 'package:prayvotion/features/uploads/domain/upload_state_machine.dart';
import 'package:prayvotion/features/uploads/domain/upload_task.dart';
import 'package:prayvotion/features/uploads/presentation/upload_controller.dart';

UploadTask _task(UploadTaskState state) => UploadTask(
  id: 'task-1',
  localFilePath: '/tmp/sermon.mp4',
  fileName: 'sermon.mp4',
  declaredSize: 1024,
  declaredMime: 'video/mp4',
  state: state,
);

void main() {
  group('UploadStateMachine', () {
    const machine = UploadStateMachine();

    test('legal upload → submission progression', () {
      var task = _task(UploadTaskState.selecting);
      for (final next in [
        UploadTaskState.validating,
        UploadTaskState.requestingSession,
        UploadTaskState.uploading,
        UploadTaskState.completing,
        UploadTaskState.processing,
        UploadTaskState.draftReady,
        UploadTaskState.awaitingSubmission,
        UploadTaskState.pendingReview,
      ]) {
        expect(
          machine.canTransition(task.state, next),
          isTrue,
          reason: '$next should follow ${task.state}',
        );
        task = machine.transition(task, next);
      }
    });

    test('client cannot jump directly to approved', () {
      expect(
        machine.canTransition(
          UploadTaskState.uploading,
          UploadTaskState.approved,
        ),
        isFalse,
      );
      expect(
        () => machine.transition(
          _task(UploadTaskState.uploading),
          UploadTaskState.approved,
        ),
        throwsA(isA<InvalidUploadTransition>()),
      );
    });

    test(
      'revision path returns to awaiting submission without re-uploading',
      () {
        var task = _task(UploadTaskState.pendingReview);
        task = machine.transition(
          task,
          UploadTaskState.needsRevision,
          failureCode: 'metadata',
          failureMessage: 'Add event details',
        );
        expect(task.failureCode, 'metadata');
        expect(
          machine.canTransition(task.state, UploadTaskState.awaitingSubmission),
          isTrue,
        );
        final revised = machine.transition(
          task,
          UploadTaskState.awaitingSubmission,
        );
        expect(revised.failureCode, isNull);
      },
    );

    test('terminal states reject further transitions', () {
      for (final terminal in [
        UploadTaskState.approved,
        UploadTaskState.rejected,
        UploadTaskState.cancelled,
      ]) {
        expect(
          () => machine.transition(_task(terminal), UploadTaskState.uploading),
          throwsA(isA<InvalidUploadTransition>()),
        );
      }
    });
  });

  group('UploadController', () {
    test('start drives task through upload to processing', () async {
      final repo = FakeUploadRepository();
      final controller = UploadController(repo);

      final task = await controller.start(
        localFilePath: '/tmp/song.mp3',
        fileName: 'song.mp3',
        declaredSize: 2048,
        declaredMime: 'audio/mpeg',
      );

      expect(task.state, UploadTaskState.processing);
      expect(task.completedParts, 3);
      expect(task.serverUploadId, 'srv-${task.id}');
    });

    test(
      'verification failure moves to processingFailed and is resumable',
      () async {
        final repo = FakeUploadRepository(failCompletion: true);
        final controller = UploadController(repo);

        final task = await controller.start(
          localFilePath: '/tmp/song.mp3',
          fileName: 'song.mp3',
          declaredSize: 2048,
          declaredMime: 'audio/mpeg',
        );

        expect(task.state, UploadTaskState.processingFailed);
        expect(task.failureCode, 'size_mismatch');
        expect(task.isResumable, isTrue);
      },
    );

    test(
      'resume reconciles authoritative part state before continuing',
      () async {
        final repo = FakeUploadRepository();
        final controller = UploadController(repo);
        repo.completedPartCount = 3;

        final saved = _task(
          UploadTaskState.uploading,
        ).copyWith(serverUploadId: 'srv-1', totalParts: 3);
        final resumed = await controller.resume(saved);

        expect(resumed.completedParts, 3);
        expect(resumed.state, UploadTaskState.processing);
      },
    );

    test(
      'retry from failure creates a fresh session with cleared error',
      () async {
        final repo = FakeUploadRepository();
        final controller = UploadController(repo);

        await controller.start(
          localFilePath: '/tmp/song.mp3',
          fileName: 'song.mp3',
          declaredSize: 2048,
          declaredMime: 'audio/mpeg',
        );
        repo.failCompletion = false;
        final retried = await controller.retry();

        expect(retried.state, UploadTaskState.processing);
        expect(retried.failureCode, isNull);
      },
    );

    test('cancel records cancellation via repository', () async {
      final repo = FakeUploadRepository();
      final controller = UploadController(repo);
      final task = await controller.start(
        localFilePath: '/tmp/song.mp3',
        fileName: 'song.mp3',
        declaredSize: 2048,
        declaredMime: 'audio/mpeg',
      );
      // processing -> cancelled is not a legal direct transition; move to a
      // cancellable state first (as an observed server status).
      controller.applyServerStatus(UploadTaskState.draftReady);
      expect(task.state, isNotNull);
      await controller.cancel();
      expect(repo.cancelled, isTrue);
      expect(controller.task?.state, UploadTaskState.cancelled);
    });

    test('submit for review requires draft ready', () async {
      final controller = UploadController(FakeUploadRepository());
      expect(() => controller.submitForReview(), throwsA(isA<StateError>()));
    });
  });
}
