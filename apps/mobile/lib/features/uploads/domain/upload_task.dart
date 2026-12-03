/// Client-side view of the durable upload workflow (plan §5.7, §5.8).
/// This is a local task record kept in Drift in later slices; the state machine
/// and its transitions are defined here so they can be unit tested in isolation.
enum UploadTaskState {
  selecting,
  validating,
  requestingSession,
  uploading,
  completing,
  processing,
  draftReady,
  awaitingSubmission,
  pendingReview,
  needsRevision,
  approved,
  rejected,
  processingFailed,
  cancelled,
}

class UploadTask {
  final String id;
  final String localFilePath;
  final String fileName;
  final int declaredSize;
  final String declaredMime;
  final UploadTaskState state;
  final int bytesUploaded;
  final int totalParts;
  final int completedParts;
  final String? serverUploadId;
  final String? failureCode;
  final String? failureMessage;

  const UploadTask({
    required this.id,
    required this.localFilePath,
    required this.fileName,
    required this.declaredSize,
    required this.declaredMime,
    required this.state,
    this.bytesUploaded = 0,
    this.totalParts = 0,
    this.completedParts = 0,
    this.serverUploadId,
    this.failureCode,
    this.failureMessage,
  });

  double get progress {
    if (totalParts <= 0) return 0;
    return completedParts / totalParts;
  }

  bool get isResumable =>
      state == UploadTaskState.uploading ||
      state == UploadTaskState.processingFailed;

  bool get isTerminal =>
      state == UploadTaskState.approved ||
      state == UploadTaskState.rejected ||
      state == UploadTaskState.cancelled;

  UploadTask copyWith({
    String? id,
    String? localFilePath,
    String? fileName,
    int? declaredSize,
    String? declaredMime,
    UploadTaskState? state,
    int? bytesUploaded,
    int? totalParts,
    int? completedParts,
    String? serverUploadId,
    String? failureCode,
    String? failureMessage,
    bool clearFailure = false,
  }) {
    return UploadTask(
      id: id ?? this.id,
      localFilePath: localFilePath ?? this.localFilePath,
      fileName: fileName ?? this.fileName,
      declaredSize: declaredSize ?? this.declaredSize,
      declaredMime: declaredMime ?? this.declaredMime,
      state: state ?? this.state,
      bytesUploaded: bytesUploaded ?? this.bytesUploaded,
      totalParts: totalParts ?? this.totalParts,
      completedParts: completedParts ?? this.completedParts,
      serverUploadId: serverUploadId ?? this.serverUploadId,
      failureCode: clearFailure ? null : (failureCode ?? this.failureCode),
      failureMessage: clearFailure
          ? null
          : (failureMessage ?? this.failureMessage),
    );
  }
}
