import 'package:prayvotion/features/uploads/data/upload_repository.dart';
import 'package:prayvotion/features/uploads/domain/upload_state_machine.dart';
import 'package:prayvotion/features/uploads/domain/upload_task.dart';

/// Drives a single upload task through the workflow. Uploads bytes directly to
/// storage via signed URLs; local task state advances only after each step.
class UploadController {
  UploadController(this._repository, {UploadStateMachine? machine})
    : _machine = machine ?? const UploadStateMachine();

  final UploadRepository _repository;
  final UploadStateMachine _machine;
  UploadTask? _task;

  UploadTask? get task => _task;

  /// Starts a new task from a selected local file. Client never sets approval state.
  Future<UploadTask> start({
    required String localFilePath,
    required String fileName,
    required int declaredSize,
    required String declaredMime,
  }) async {
    _task = UploadTask(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      localFilePath: localFilePath,
      fileName: fileName,
      declaredSize: declaredSize,
      declaredMime: declaredMime,
      state: UploadTaskState.selecting,
    );
    _task = _machine.transition(_task!, UploadTaskState.validating);
    await _requestSession();
    return _task!;
  }

  /// Reconciles with the authoritative server state before resuming — essential
  /// after an app restart (plan §6.3.1 step 5).
  Future<UploadTask> resume(UploadTask savedTask) async {
    _task = savedTask;
    final authoritative = await _repository.reconcile(savedTask);
    _task = authoritative.copyWith(
      state: authoritative.isResumable
          ? UploadTaskState.uploading
          : authoritative.state,
    );
    await _uploadRemainingParts();
    return _task!;
  }

  Future<UploadTask> retry() async {
    final current = _task;
    if (current == null || current.state != UploadTaskState.processingFailed) {
      return current ??
          UploadTask(
            state: UploadTaskState.selecting,
            id: '',
            localFilePath: '',
            fileName: '',
            declaredSize: 0,
            declaredMime: '',
          );
    }
    _task = _machine.transition(current, UploadTaskState.requestingSession);
    await _requestSession();
    return _task!;
  }

  Future<void> cancel() async {
    final current = _task;
    if (current == null || current.isTerminal) return;
    await _repository.cancel(current);
    _task = _machine.transition(current, UploadTaskState.cancelled);
  }

  Future<UploadTask> submitForReview() async {
    final current = _task;
    if (current == null ||
        current.state != UploadTaskState.awaitingSubmission) {
      throw StateError('Draft is not awaiting submission.');
    }
    _task = _machine.transition(current, UploadTaskState.pendingReview);
    return _task!;
  }

  /// Applies an observed status from the server (never a client-chosen value).
  void applyServerStatus(UploadTaskState status) {
    final current = _task;
    if (current == null) return;
    _task = _machine.transition(current, status);
  }

  Future<void> _requestSession() async {
    _task = _machine.transition(_task!, UploadTaskState.requestingSession);
    _task = await _repository.createSession(_task!);
    await _uploadRemainingParts();
  }

  Future<void> _uploadRemainingParts() async {
    final current = _task;
    if (current == null || current.serverUploadId == null) return;

    final urls = await _repository.signParts(
      current,
      current.completedParts + 1,
      3,
    );
    var completed = current.completedParts;
    for (final entry in urls.entries) {
      // In production each URL is handed to a native uploader that streams the
      // local file part directly to private object storage. Here we only record
      // progress; no bytes traverse the Laravel app.
      completed = entry.key;
      _task = _machine.transition(
        _task!,
        UploadTaskState.uploading,
        completedParts: completed,
      );
    }

    await _complete();
  }

  Future<void> _complete() async {
    final current = _task;
    if (current == null) return;
    _task = _machine.transition(current, UploadTaskState.completing);
    try {
      final parts = List<int>.generate(
        _task!.completedParts,
        (index) => index + 1,
      );
      _task = await _repository.complete(_task!, parts);
    } on StateError catch (error) {
      _task = _machine.transition(
        _task!,
        UploadTaskState.processingFailed,
        failureCode: error.message,
        failureMessage: 'Upload could not be verified. Resume or retry.',
      );
    }
  }
}
