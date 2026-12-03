import 'package:prayvotion/features/uploads/data/upload_repository.dart';
import 'package:prayvotion/features/uploads/domain/upload_task.dart';

/// In-memory repository for unit tests and local development. Never sends bytes
/// through the app server: it only simulates short-lived signed part URLs.
class FakeUploadRepository implements UploadRepository {
  FakeUploadRepository({this.failCompletion = false});

  bool failCompletion;
  int completedPartCount = 0;
  bool cancelled = false;

  @override
  Future<UploadTask> createSession(UploadTask task) async {
    return task.copyWith(
      state: UploadTaskState.uploading,
      serverUploadId: 'srv-${task.id}',
      totalParts: 3,
      clearFailure: true,
    );
  }

  @override
  Future<Map<int, Uri>> signParts(
    UploadTask task,
    int fromPart,
    int count,
  ) async {
    final urls = <int, Uri>{};
    final lastPart = task.totalParts > 0
        ? task.totalParts
        : fromPart + count - 1;
    for (
      var part = fromPart;
      part <= lastPart && part < fromPart + count;
      part++
    ) {
      urls[part] = Uri.parse(
        'https://storage.invalid/${task.id}?part=$part&expires=600',
      );
    }
    return urls;
  }

  @override
  Future<UploadTask> reconcile(UploadTask task) async {
    return task.copyWith(completedParts: completedPartCount);
  }

  @override
  Future<UploadTask> complete(UploadTask task, List<int> completedParts) async {
    if (failCompletion) {
      throw StateError('size_mismatch');
    }
    return task.copyWith(
      state: UploadTaskState.processing,
      completedParts: completedParts.length,
    );
  }

  @override
  Future<void> cancel(UploadTask task) async {
    cancelled = true;
  }

  @override
  Future<Uri> preview(UploadTask task) async {
    return Uri.parse('https://storage.invalid/${task.id}?preview&expires=600');
  }
}
