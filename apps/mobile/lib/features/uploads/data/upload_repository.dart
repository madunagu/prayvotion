import 'package:prayvotion/features/uploads/domain/upload_task.dart';

/// Contract for the upload workflow. The HTTP implementation (Dio) is wired in a
/// later slice; fakes implement this for controller/state-machine tests.
abstract interface class UploadRepository {
  Future<UploadTask> createSession(UploadTask task);

  Future<Map<int, Uri>> signParts(UploadTask task, int fromPart, int count);

  Future<UploadTask> reconcile(UploadTask task);

  Future<UploadTask> complete(UploadTask task, List<int> completedParts);

  Future<void> cancel(UploadTask task);

  Future<Uri> preview(UploadTask task);
}

/// Models the data-server's multipart response (part number -> signed URL).
class UploadInstructions {
  final String uploadId;
  final int partSize;
  final int totalParts;
  final Map<int, Uri> partUrls;

  const UploadInstructions({
    required this.uploadId,
    required this.partSize,
    required this.totalParts,
    required this.partUrls,
  });
}
