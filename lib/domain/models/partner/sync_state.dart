/// Local sync engine state row (`sync_state`, singleton `id = 1`).
class SyncState {
  final String mode; // 'offline' | 'online'
  final String? userId;
  final String? email;
  final String? displayName;
  final String? deviceId;
  final String timezoneId;
  final int lastCursorRev;
  final int? lastSyncedAtMs;
  final bool syncPaused;

  const SyncState({
    this.mode = 'offline',
    this.userId,
    this.email,
    this.displayName,
    this.deviceId,
    this.timezoneId = 'UTC',
    this.lastCursorRev = 0,
    this.lastSyncedAtMs,
    this.syncPaused = false,
  });

  bool get isOnlineMode => mode == 'online' && userId != null && !syncPaused;

  SyncState copyWith({
    String? mode,
    String? userId,
    String? email,
    String? displayName,
    String? deviceId,
    String? timezoneId,
    int? lastCursorRev,
    int? lastSyncedAtMs,
    bool? syncPaused,
    bool clearAccount = false,
  }) {
    return SyncState(
      mode: mode ?? this.mode,
      userId: clearAccount ? null : (userId ?? this.userId),
      email: clearAccount ? null : (email ?? this.email),
      displayName: clearAccount ? null : (displayName ?? this.displayName),
      deviceId: clearAccount ? null : (deviceId ?? this.deviceId),
      timezoneId: timezoneId ?? this.timezoneId,
      lastCursorRev: clearAccount ? 0 : (lastCursorRev ?? this.lastCursorRev),
      lastSyncedAtMs: clearAccount ? null : (lastSyncedAtMs ?? this.lastSyncedAtMs),
      syncPaused: clearAccount ? false : (syncPaused ?? this.syncPaused),
    );
  }

  Map<String, dynamic> toDbMap() => {
        'id': 1,
        'mode': mode,
        'userId': userId,
        'email': email,
        'displayName': displayName,
        'deviceId': deviceId,
        'timezoneId': timezoneId,
        'lastCursorRev': lastCursorRev,
        'lastSyncedAtMs': lastSyncedAtMs,
        'syncPaused': syncPaused ? 1 : 0,
      };

  factory SyncState.fromDbMap(Map<String, dynamic> map) {
    return SyncState(
      mode: (map['mode'] as String?) ?? 'offline',
      userId: map['userId'] as String?,
      email: map['email'] as String?,
      displayName: map['displayName'] as String?,
      deviceId: map['deviceId'] as String?,
      timezoneId: (map['timezoneId'] as String?) ?? 'UTC',
      lastCursorRev: (map['lastCursorRev'] as num?)?.toInt() ?? 0,
      lastSyncedAtMs: (map['lastSyncedAtMs'] as num?)?.toInt(),
      syncPaused: ((map['syncPaused'] as num?)?.toInt() ?? 0) == 1,
    );
  }
}

/// Queued outbound mutation waiting for connectivity or retry.
class SyncOutboxItem {
  final String id;
  final String idempotencyKey;
  final String ownerUserId;
  final String entityType;
  final String? entityId;
  final String httpMethod;
  final String endpointPath;
  final String payloadJson;
  final int? expectedRev;
  final int attempts;
  final int nextRetryMs;
  final String? lastError;
  final int createdAtMs;

  const SyncOutboxItem({
    required this.id,
    required this.idempotencyKey,
    required this.ownerUserId,
    required this.entityType,
    this.entityId,
    required this.httpMethod,
    required this.endpointPath,
    required this.payloadJson,
    this.expectedRev,
    this.attempts = 0,
    required this.nextRetryMs,
    this.lastError,
    required this.createdAtMs,
  });

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'idempotencyKey': idempotencyKey,
        'ownerUserId': ownerUserId,
        'entityType': entityType,
        'entityId': entityId,
        'httpMethod': httpMethod,
        'endpointPath': endpointPath,
        'payloadJson': payloadJson,
        'expectedRev': expectedRev,
        'attempts': attempts,
        'nextRetryMs': nextRetryMs,
        'lastError': lastError,
        'createdAtMs': createdAtMs,
      };

  factory SyncOutboxItem.fromDbMap(Map<String, dynamic> map) {
    return SyncOutboxItem(
      id: map['id'] as String,
      idempotencyKey: map['idempotencyKey'] as String,
      ownerUserId: map['ownerUserId'] as String,
      entityType: map['entityType'] as String,
      entityId: map['entityId'] as String?,
      httpMethod: map['httpMethod'] as String,
      endpointPath: map['endpointPath'] as String,
      payloadJson: map['payloadJson'] as String,
      expectedRev: (map['expectedRev'] as num?)?.toInt(),
      attempts: (map['attempts'] as num?)?.toInt() ?? 0,
      nextRetryMs: (map['nextRetryMs'] as num?)?.toInt() ?? 0,
      lastError: map['lastError'] as String?,
      createdAtMs: (map['createdAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Redacted local-only diagnostic record (zero tokens, emails, or drug names).
class SyncDiagnosticEntry {
  final int? id;
  final int tsMs;
  final String category;
  final int? statusCode;
  final String summary;

  const SyncDiagnosticEntry({
    this.id,
    required this.tsMs,
    required this.category,
    this.statusCode,
    required this.summary,
  });

  factory SyncDiagnosticEntry.fromDbMap(Map<String, dynamic> map) {
    return SyncDiagnosticEntry(
      id: (map['id'] as num?)?.toInt(),
      tsMs: (map['tsMs'] as num).toInt(),
      category: map['category'] as String,
      statusCode: (map['statusCode'] as num?)?.toInt(),
      summary: map['summary'] as String,
    );
  }
}
