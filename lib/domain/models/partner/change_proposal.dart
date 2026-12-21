/// Partner-submitted change proposal waiting for owner approval.
class ChangeProposal {
  final String id;
  final String ownerUserId;
  final String proposedByUserId;
  final String proposerDisplayName;
  final String entityType; // 'medicine' | 'hydration_profile'
  final String? entityId;
  final String action; // 'create' | 'update' | 'delete'
  final int? baseRev;
  final String payloadJson;
  final String status; // 'pending' | 'stale' | 'approved' | 'rejected' | 'expired' | 'withdrawn'
  final int expiresAtMs;
  final int createdAtMs;
  final int updatedAtMs;

  const ChangeProposal({
    required this.id,
    required this.ownerUserId,
    required this.proposedByUserId,
    this.proposerDisplayName = 'Partner',
    required this.entityType,
    this.entityId,
    required this.action,
    this.baseRev,
    required this.payloadJson,
    required this.status,
    required this.expiresAtMs,
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'ownerUserId': ownerUserId,
        'proposedByUserId': proposedByUserId,
        'proposerDisplayName': proposerDisplayName,
        'entityType': entityType,
        'entityId': entityId,
        'action': action,
        'baseRev': baseRev,
        'payloadJson': payloadJson,
        'status': status,
        'expiresAtMs': expiresAtMs,
        'createdAtMs': createdAtMs,
        'updatedAtMs': updatedAtMs,
      };

  factory ChangeProposal.fromDbOrApiMap(Map<String, dynamic> map) {
    return ChangeProposal(
      id: map['id'] as String,
      ownerUserId: (map['ownerUserId'] ?? map['owner_user_id']) as String,
      proposedByUserId: (map['proposedByUserId'] ?? map['proposed_by_user_id']) as String,
      proposerDisplayName:
          ((map['proposerDisplayName'] ?? map['proposer_display_name']) as String?) ?? 'Partner',
      entityType: (map['entityType'] ?? map['entity_type']) as String,
      entityId: (map['entityId'] ?? map['entity_id']) as String?,
      action: map['action'] as String,
      baseRev: ((map['baseRev'] ?? map['base_rev']) as num?)?.toInt(),
      payloadJson: (map['payloadJson'] ?? map['payload_json']) as String,
      status: map['status'] as String,
      expiresAtMs: ((map['expiresAtMs'] ?? map['expires_at_ms']) as num?)?.toInt() ?? 0,
      createdAtMs: ((map['createdAtMs'] ?? map['created_at_ms']) as num?)?.toInt() ?? 0,
      updatedAtMs: ((map['updatedAtMs'] ?? map['updated_at_ms']) as num?)?.toInt() ?? 0,
    );
  }
}
