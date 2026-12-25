/// Incoming partner or remote-edit alert mirrored into local SQLite.
class PartnerAlert {
  final String id;
  final String ownerUserId;
  final String? linkId;
  final String alertType;
  final String? entityId;
  final String title;
  final String body;
  final String redactedBody;
  final int? deliveredAtMs;
  final int? readAtMs;
  final int createdAtMs;

  const PartnerAlert({
    required this.id,
    required this.ownerUserId,
    this.linkId,
    required this.alertType,
    this.entityId,
    required this.title,
    required this.body,
    required this.redactedBody,
    this.deliveredAtMs,
    this.readAtMs,
    required this.createdAtMs,
  });

  bool get isUnread => readAtMs == null;

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'ownerUserId': ownerUserId,
        'linkId': linkId,
        'alertType': alertType,
        'entityId': entityId,
        'title': title,
        'body': body,
        'redactedBody': redactedBody,
        'deliveredAtMs': deliveredAtMs,
        'readAtMs': readAtMs,
        'createdAtMs': createdAtMs,
      };

  factory PartnerAlert.fromDbOrApiMap(Map<String, dynamic> map) {
    return PartnerAlert(
      id: map['id'] as String,
      ownerUserId: (map['ownerUserId'] ?? map['owner_user_id']) as String,
      linkId: (map['linkId'] ?? map['link_id']) as String?,
      alertType: (map['alertType'] ?? map['alert_type']) as String,
      entityId: (map['entityId'] ?? map['entity_id']) as String?,
      title: (map['title'] as String?) ?? 'Partner alert',
      body: (map['body'] as String?) ?? '',
      redactedBody: ((map['redactedBody'] ?? map['redacted_body']) as String?) ??
          'Partner alert received.',
      deliveredAtMs: ((map['deliveredAtMs'] ?? map['delivered_at_ms']) as num?)?.toInt(),
      readAtMs: ((map['readAtMs'] ?? map['read_at_ms']) as num?)?.toInt(),
      createdAtMs: ((map['createdAtMs'] ?? map['created_at_ms']) as num?)?.toInt() ?? 0,
    );
  }
}
