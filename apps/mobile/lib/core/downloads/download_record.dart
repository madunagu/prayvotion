/// Local download record persisted in Drift/SQLite (plan §12). Nothing here is a
/// durable business truth — the server re-authorises a fresh URL on reconnect.
enum DownloadStatus { queued, downloading, paused, completed, failed }

enum DownloadMode { audio, video }

/// Explicit user downloads are durable; temporary cache is evictable. Explicit
/// downloads are never removed by automatic cache eviction.
enum DownloadKind { explicit, cache }

class DownloadRecord {
  final String mediaId;
  final DownloadMode mode;
  final String rendition; // stable rendition id / quality
  final String localAssetId; // local path / asset reference
  final DownloadStatus status;
  final int bytesReceived;
  final int totalBytes;
  final String? checksum;
  final DateTime createdAt;
  final DateTime? completedAt;
  final String? lastError;
  final DownloadKind kind;

  const DownloadRecord({
    required this.mediaId,
    required this.mode,
    required this.rendition,
    required this.localAssetId,
    required this.status,
    required this.bytesReceived,
    required this.totalBytes,
    required this.createdAt,
    this.checksum,
    this.completedAt,
    this.lastError,
    this.kind = DownloadKind.explicit,
  });

  bool get isExplicit => kind == DownloadKind.explicit;
  bool get isCompleted => status == DownloadStatus.completed;

  DownloadRecord copyWith({
    DownloadStatus? status,
    int? bytesReceived,
    int? totalBytes,
    String? checksum,
    DateTime? completedAt,
    String? lastError,
    bool clearError = false,
  }) => DownloadRecord(
    mediaId: mediaId,
    mode: mode,
    rendition: rendition,
    localAssetId: localAssetId,
    status: status ?? this.status,
    bytesReceived: bytesReceived ?? this.bytesReceived,
    totalBytes: totalBytes ?? this.totalBytes,
    checksum: checksum ?? this.checksum,
    createdAt: createdAt,
    completedAt: completedAt ?? this.completedAt,
    lastError: clearError ? null : (lastError ?? this.lastError),
    kind: kind,
  );

  factory DownloadRecord.fromMap(Map<String, dynamic> map) => DownloadRecord(
    mediaId: map['media_id']?.toString() ?? '',
    mode: DownloadMode.values.firstWhere(
      (m) => m.name == map['mode'],
      orElse: () => DownloadMode.audio,
    ),
    rendition: map['rendition']?.toString() ?? '',
    localAssetId: map['local_asset_id']?.toString() ?? '',
    status: DownloadStatus.values.firstWhere(
      (s) => s.name == map['status'],
      orElse: () => DownloadStatus.failed,
    ),
    bytesReceived: (map['bytes_received'] as num?)?.toInt() ?? 0,
    totalBytes: (map['total_bytes'] as num?)?.toInt() ?? 0,
    checksum: map['checksum']?.toString(),
    createdAt:
        DateTime.tryParse(map['created_at']?.toString() ?? '') ??
        DateTime.now().toUtc(),
    completedAt: map['completed_at'] == null
        ? null
        : DateTime.tryParse(map['completed_at'].toString()),
    lastError: map['last_error']?.toString(),
    kind: DownloadKind.values.firstWhere(
      (k) => k.name == map['kind'],
      orElse: () => DownloadKind.explicit,
    ),
  );

  /// Serialises to/from SQLite (Drift) in production.
  Map<String, Object?> toMap() => {
    'media_id': mediaId,
    'mode': mode.name,
    'rendition': rendition,
    'local_asset_id': localAssetId,
    'status': status.name,
    'bytes_received': bytesReceived,
    'total_bytes': totalBytes,
    'checksum': checksum,
    'created_at': createdAt.toUtc().toIso8601String(),
    'completed_at': completedAt?.toUtc().toIso8601String(),
    'last_error': lastError,
    'kind': kind.name,
  };

  // factory DownloadRecord.fromMap(Map<String, Object?> map) => DownloadRecord(
  //   mediaId: map['media_id']?.toString() ?? '',
  //   mode: DownloadMode.values.firstWhere(
  //     (m) => m.name == map['mode'],
  //     orElse: () => DownloadMode.audio,
  //   ),
  //   rendition: map['rendition']?.toString() ?? '',
  //   localAssetId: map['local_asset_id']?.toString() ?? '',
  //   status: DownloadStatus.values.firstWhere(
  //     (s) => s.name == map['status'],
  //     orElse: () => DownloadStatus.failed,
  //   ),
  //   bytesReceived: (map['bytes_received'] as num?)?.toInt() ?? 0,
  //   totalBytes: (map['total_bytes'] as num?)?.toInt() ?? 0,
  //   checksum: map['checksum']?.toString(),
  //   createdAt:
  //       DateTime.tryParse(map['created_at']?.toString() ?? '')?.toUtc() ??
  //       DateTime.now().toUtc(),
  //   completedAt: map['completed_at'] == null
  //       ? null
  //       : DateTime.tryParse(map['completed_at']!.toString())?.toUtc(),
  //   lastError: map['last_error']?.toString(),
  //   kind: DownloadKind.values.firstWhere(
  //     (k) => k.name == map['kind'],
  //     orElse: () => DownloadKind.explicit,
  //   ),
  // );
}
