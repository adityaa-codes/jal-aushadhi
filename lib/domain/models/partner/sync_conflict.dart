/// Rejected offline outbox mutation preserved for explicit user review (Q20).
class SyncConflict {
  final String id;
  final String ownerUserId;
  final String entityType; // 'medicine' | 'hydration_profile'
  final String entityId;
  final String localDraftJson;
  final String serverSnapshotJson;
  final int serverRev;
  final String status; // 'open' | 'kept_server' | 'reapplied'
  final int createdAtMs;

  const SyncConflict({
    required this.id,
    required this.ownerUserId,
    required this.entityType,
    required this.entityId,
    required this.localDraftJson,
    required this.serverSnapshotJson,
    required this.serverRev,
    this.status = 'open',
    required this.createdAtMs,
  });

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'ownerUserId': ownerUserId,
        'entityType': entityType,
        'entityId': entityId,
        'localDraftJson': localDraftJson,
        'serverSnapshotJson': serverSnapshotJson,
        'serverRev': serverRev,
        'status': status,
        'createdAtMs': createdAtMs,
      };

  factory SyncConflict.fromDbMap(Map<String, dynamic> map) {
    return SyncConflict(
      id: map['id'] as String,
      ownerUserId: map['ownerUserId'] as String,
      entityType: map['entityType'] as String,
      entityId: map['entityId'] as String,
      localDraftJson: map['localDraftJson'] as String,
      serverSnapshotJson: map['serverSnapshotJson'] as String,
      serverRev: (map['serverRev'] as num).toInt(),
      status: (map['status'] as String?) ?? 'open',
      createdAtMs: (map['createdAtMs'] as num).toInt(),
    );
  }
}
