import 'dart:convert';
import 'package:flutter/foundation.dart';

/// Server-enforced permission scopes for a linked partner.
class PartnerScopes {
  final bool canViewMeds;
  final bool canManageMeds;
  final bool canViewWater;
  final bool canManageWaterSettings;
  final bool canViewLogs;
  final bool canLogOnBehalf;
  final bool canReceiveAlerts;

  const PartnerScopes({
    this.canViewMeds = true,
    this.canManageMeds = false,
    this.canViewWater = true,
    this.canManageWaterSettings = false,
    this.canViewLogs = true,
    this.canLogOnBehalf = false,
    this.canReceiveAlerts = true,
  });

  Map<String, dynamic> toJson() => {
        'canViewMeds': canViewMeds,
        'canManageMeds': canManageMeds,
        'canViewWater': canViewWater,
        'canManageWaterSettings': canManageWaterSettings,
        'canViewLogs': canViewLogs,
        'canLogOnBehalf': canLogOnBehalf,
        'canReceiveAlerts': canReceiveAlerts,
      };

  String toJsonString() => json.encode(toJson());

  factory PartnerScopes.fromJson(Map<String, dynamic> map) {
    return PartnerScopes(
      canViewMeds: _readBool(map['canViewMeds'], fallback: true),
      canManageMeds: _readBool(map['canManageMeds'], fallback: false),
      canViewWater: _readBool(map['canViewWater'], fallback: true),
      canManageWaterSettings: _readBool(map['canManageWaterSettings'], fallback: false),
      canViewLogs: _readBool(map['canViewLogs'], fallback: true),
      canLogOnBehalf: _readBool(map['canLogOnBehalf'], fallback: false),
      canReceiveAlerts: _readBool(map['canReceiveAlerts'], fallback: true),
    );
  }

  factory PartnerScopes.fromJsonString(String raw) {
    try {
      final decoded = json.decode(raw);
      if (decoded is Map<String, dynamic>) {
        return PartnerScopes.fromJson(decoded);
      }
    } on FormatException catch (e) {
      if (kDebugMode) {
        debugPrint('PartnerScopes.fromJsonString invalid JSON: $e');
      }
    }
    return const PartnerScopes();
  }
}

/// Receiver-controlled notification preferences matching Q11 quiet defaults.
class PartnerAlertPrefs {
  final bool notifyMissedCritical;
  final bool notifyMissedStandard;
  final bool notifyHydrationDeficit;
  final bool notifyLowStock;
  final bool notifyDoseActivity;

  const PartnerAlertPrefs({
    this.notifyMissedCritical = true,
    this.notifyMissedStandard = false,
    this.notifyHydrationDeficit = true,
    this.notifyLowStock = true,
    this.notifyDoseActivity = false,
  });

  Map<String, dynamic> toJson() => {
        'notifyMissedCritical': notifyMissedCritical,
        'notifyMissedStandard': notifyMissedStandard,
        'notifyHydrationDeficit': notifyHydrationDeficit,
        'notifyLowStock': notifyLowStock,
        'notifyDoseActivity': notifyDoseActivity,
      };

  String toJsonString() => json.encode(toJson());

  factory PartnerAlertPrefs.fromJson(Map<String, dynamic> map) {
    return PartnerAlertPrefs(
      notifyMissedCritical: _readBool(map['notifyMissedCritical'], fallback: true),
      notifyMissedStandard: _readBool(map['notifyMissedStandard'], fallback: false),
      notifyHydrationDeficit: _readBool(map['notifyHydrationDeficit'], fallback: true),
      notifyLowStock: _readBool(map['notifyLowStock'], fallback: true),
      notifyDoseActivity: _readBool(map['notifyDoseActivity'], fallback: false),
    );
  }

  factory PartnerAlertPrefs.fromJsonString(String raw) {
    try {
      final decoded = json.decode(raw);
      if (decoded is Map<String, dynamic>) {
        return PartnerAlertPrefs.fromJson(decoded);
      }
    } on FormatException catch (e) {
      if (kDebugMode) {
        debugPrint('PartnerAlertPrefs.fromJsonString invalid JSON: $e');
      }
    }
    return const PartnerAlertPrefs();
  }
}

bool _readBool(Object? raw, {required bool fallback}) {
  return switch (raw) {
    final bool b => b,
    final num n => n.toInt() == 1,
    _ => fallback,
  };
}
