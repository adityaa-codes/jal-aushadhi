import 'partner_scopes.dart';

/// Represents an outgoing (owner) or incoming (partner) care link.
class PartnerLink {
  final String id;
  final String ownerUserId;
  final String partnerUserId;
  final String direction; // 'outgoing_owner' | 'incoming_partner'
  final String peerDisplayName;
  final String peerTimezoneId;
  final String status; // 'pending_owner_approval' | 'active' | 'revoked'
  final String applyMode; // 'propose' | 'direct'
  final PartnerScopes scopes;
  final PartnerAlertPrefs alertPrefs;
  final String receiverPriority; // 'standard' | 'urgent'
  final bool receiverMuted;
  final String? quietStartHhmm;
  final String? quietEndHhmm;
  final int lastCursorRev;
  final int updatedAtMs;

  const PartnerLink({
    required this.id,
    required this.ownerUserId,
    required this.partnerUserId,
    required this.direction,
    required this.peerDisplayName,
    required this.peerTimezoneId,
    required this.status,
    this.applyMode = 'propose',
    this.scopes = const PartnerScopes(),
    this.alertPrefs = const PartnerAlertPrefs(),
    this.receiverPriority = 'standard',
    this.receiverMuted = false,
    this.quietStartHhmm,
    this.quietEndHhmm,
    this.lastCursorRev = 0,
    required this.updatedAtMs,
  });

  bool get isActive => status == 'active';
  bool get isIncomingPartner => direction == 'incoming_partner';

  /// Strips control characters and caps length for untrusted peer labels.
  static String sanitizeLabel(String raw, {int maxLen = 64}) {
    final cleaned = raw
        .replaceAll(RegExp(r'[\u0000-\u001F\u007F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return 'Partner';
    return cleaned.length > maxLen ? cleaned.substring(0, maxLen) : cleaned;
  }

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'ownerUserId': ownerUserId,
        'partnerUserId': partnerUserId,
        'direction': direction,
        'peerDisplayName': sanitizeLabel(peerDisplayName),
        'peerTimezoneId': peerTimezoneId,
        'status': status,
        'applyMode': applyMode,
        'scopesJson': scopes.toJsonString(),
        'alertPrefsJson': alertPrefs.toJsonString(),
        'receiverPriority': receiverPriority,
        'receiverMuted': receiverMuted ? 1 : 0,
        'quietStartHhmm': quietStartHhmm,
        'quietEndHhmm': quietEndHhmm,
        'lastCursorRev': lastCursorRev,
        'updatedAtMs': updatedAtMs,
      };

  factory PartnerLink.fromDbMap(Map<String, dynamic> map) {
    return PartnerLink(
      id: map['id'] as String,
      ownerUserId: map['ownerUserId'] as String,
      partnerUserId: map['partnerUserId'] as String,
      direction: map['direction'] as String,
      peerDisplayName: sanitizeLabel((map['peerDisplayName'] as String?) ?? 'Partner'),
      peerTimezoneId: (map['peerTimezoneId'] as String?) ?? 'UTC',
      status: map['status'] as String,
      applyMode: (map['applyMode'] as String?) ?? 'propose',
      scopes: PartnerScopes.fromJsonString((map['scopesJson'] as String?) ?? '{}'),
      alertPrefs: PartnerAlertPrefs.fromJsonString((map['alertPrefsJson'] as String?) ?? '{}'),
      receiverPriority: (map['receiverPriority'] as String?) ?? 'standard',
      receiverMuted: ((map['receiverMuted'] as num?)?.toInt() ?? 0) == 1,
      quietStartHhmm: map['quietStartHhmm'] as String?,
      quietEndHhmm: map['quietEndHhmm'] as String?,
      lastCursorRev: (map['lastCursorRev'] as num?)?.toInt() ?? 0,
      updatedAtMs: (map['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  factory PartnerLink.fromApiJson(Map<String, dynamic> map, {int lastCursorRev = 0}) {
    final direction = (map['direction'] as String?) ?? 'incoming_partner';
    final isOutgoing = direction == 'outgoing_owner';
    final rawPeerName = isOutgoing
        ? (map['partnerDisplayName'] as String?) ?? 'Partner'
        : (map['ownerDisplayName'] as String?) ?? 'Partner';
    final rawPeerTz = isOutgoing
        ? (map['partnerTimezoneId'] as String?) ?? 'UTC'
        : (map['ownerTimezoneId'] as String?) ?? 'UTC';

    return PartnerLink(
      id: map['id'] as String,
      ownerUserId: map['ownerUserId'] as String,
      partnerUserId: map['partnerUserId'] as String,
      direction: direction,
      peerDisplayName: sanitizeLabel(rawPeerName),
      peerTimezoneId: rawPeerTz,
      status: (map['status'] as String?) ?? 'pending_owner_approval',
      applyMode: (map['applyMode'] as String?) ?? 'propose',
      scopes: map['scopes'] is Map<String, dynamic>
          ? PartnerScopes.fromJson(map['scopes'] as Map<String, dynamic>)
          : const PartnerScopes(),
      alertPrefs: map['alertPrefs'] is Map<String, dynamic>
          ? PartnerAlertPrefs.fromJson(map['alertPrefs'] as Map<String, dynamic>)
          : const PartnerAlertPrefs(),
      receiverPriority: (map['receiverPriority'] as String?) ?? 'standard',
      receiverMuted: (map['receiverMuted'] as bool?) ?? false,
      quietStartHhmm: map['quietStartHhmm'] as String?,
      quietEndHhmm: map['quietEndHhmm'] as String?,
      lastCursorRev: lastCursorRev,
      updatedAtMs: (map['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}
