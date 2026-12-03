import 'upload_task.dart';

/// Thrown when a requested transition is not legal. Keeps workflow rules out of
/// widgets and prevents the client from skipping steps or setting approval state.
class InvalidUploadTransition implements Exception {
  const InvalidUploadTransition(this.from, this.to);

  final UploadTaskState from;
  final UploadTaskState to;

  @override
  String toString() => 'Invalid upload transition: $from -> $to';
}

final class UploadStateMachine {
  const UploadStateMachine();

  static const Map<UploadTaskState, Set<UploadTaskState>> _allowed = {
    UploadTaskState.selecting: {
      UploadTaskState.validating,
      UploadTaskState.cancelled,
    },
    UploadTaskState.validating: {
      UploadTaskState.requestingSession,
      UploadTaskState.cancelled,
    },
    UploadTaskState.requestingSession: {
      UploadTaskState.uploading,
      UploadTaskState.processingFailed,
      UploadTaskState.cancelled,
    },
    UploadTaskState.uploading: {
      UploadTaskState.uploading,
      UploadTaskState.completing,
      UploadTaskState.processingFailed,
      UploadTaskState.cancelled,
    },
    UploadTaskState.completing: {
      UploadTaskState.processing,
      UploadTaskState.processingFailed,
      UploadTaskState.cancelled,
    },
    UploadTaskState.processing: {
      UploadTaskState.processing,
      UploadTaskState.draftReady,
      UploadTaskState.processingFailed,
    },
    UploadTaskState.processingFailed: {
      UploadTaskState.requestingSession,
      UploadTaskState.uploading,
      UploadTaskState.processingFailed,
      UploadTaskState.cancelled,
    },
    UploadTaskState.draftReady: {
      UploadTaskState.awaitingSubmission,
      UploadTaskState.processingFailed,
      UploadTaskState.cancelled,
    },
    UploadTaskState.awaitingSubmission: {
      UploadTaskState.pendingReview,
      UploadTaskState.draftReady,
      UploadTaskState.cancelled,
    },
    UploadTaskState.pendingReview: {
      UploadTaskState.needsRevision,
      UploadTaskState.approved,
      UploadTaskState.rejected,
    },
    UploadTaskState.needsRevision: {
      UploadTaskState.awaitingSubmission,
      UploadTaskState.rejected,
    },
    // Terminal states have no outgoing transitions.
    UploadTaskState.approved: {},
    UploadTaskState.rejected: {},
    UploadTaskState.cancelled: {},
  };

  bool canTransition(UploadTaskState from, UploadTaskState to) =>
      _allowed[from]?.contains(to) ?? false;

  /// Applies a transition. Approval/rejection are server decisions and cannot be
  /// set by the client; this method only accepts them as observations from the API.
  UploadTask transition(
    UploadTask task,
    UploadTaskState to, {
    int? completedParts,
    int? totalParts,
    String? serverUploadId,
    String? failureCode,
    String? failureMessage,
  }) {
    if (!canTransition(task.state, to)) {
      throw InvalidUploadTransition(task.state, to);
    }

    final hasFailure = failureCode != null || failureMessage != null;

    return task.copyWith(
      state: to,
      completedParts: completedParts ?? task.completedParts,
      totalParts: totalParts ?? task.totalParts,
      serverUploadId: serverUploadId ?? task.serverUploadId,
      failureCode: hasFailure ? (failureCode ?? 'unknown') : null,
      failureMessage: hasFailure ? (failureMessage ?? 'Unknown error') : null,
      clearFailure: !hasFailure && to != task.state,
    );
  }
}
