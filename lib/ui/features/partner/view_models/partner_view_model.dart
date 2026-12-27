import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../../data/services/partner/partner_api_client.dart';
import '../../../../data/services/partner/sync_engine.dart';
import '../../../../domain/models/dose_log.dart';
import '../../../../domain/models/medicine.dart';
import '../../../../domain/models/partner/change_proposal.dart';
import '../../../../domain/models/partner/hydration_profile.dart';
import '../../../../domain/models/partner/partner_alert.dart';
import '../../../../domain/models/partner/partner_link.dart';
import '../../../../domain/models/partner/partner_scopes.dart';
import '../../../../domain/models/partner/sync_conflict.dart';
import '../../../../domain/models/partner/sync_state.dart';
import '../../../../domain/models/user_settings.dart';
import '../../../../domain/models/water_log.dart';
import 'partner_context_controller.dart';

/// State owner for Partner / Online Mode hub, email/password auth, pairing, proposals, logs, and alerts.
class PartnerViewModel extends ChangeNotifier {
  PartnerViewModel({
    required this.dependencies,
    PartnerContextController? contextController,
    Uuid uuid = const Uuid(),
  })  : contextController = contextController ?? PartnerContextController(),
        _uuid = uuid;

  final AppDependencies dependencies;
  final PartnerContextController contextController;
  final Uuid _uuid;

  bool _disposed = false;
  bool hasLoaded = false;
  bool isLoading = false;
  bool isSyncing = false;
  String? errorMessage;
  String? statusMessage;

  SyncState syncState = const SyncState();
  List<PartnerLink> links = const [];
  List<PartnerAlert> alerts = const [];
  List<SyncConflict> openConflicts = const [];
  List<SyncDiagnosticEntry> diagnostics = const [];

  // Transient auth / pairing state
  String? latestRecoveryCode;
  String? latestInviteCode;
  int? latestInviteExpiresAtMs;

  // Selected partner detail cache
  List<Medicine> partnerMedicines = const [];
  List<DoseLog> partnerDoseLogs = const [];
  List<WaterLog> partnerWaterLogs = const [];
  HydrationProfile? partnerHydrationProfile;
  List<ChangeProposal> partnerProposals = const [];
  List<Map<String, dynamic>> auditLogs = const [];

  List<PartnerLink> get activeIncomingLinks =>
      links.where((l) => l.isActive && l.isIncomingPartner).toList();

  int get unreadAlertsCount => alerts.where((a) => a.isUnread).length;

  int get activeLinkCount =>
      links.where((l) => l.status == 'active' || l.status == 'pending_owner_approval').length;

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> loadLocalState() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      syncState = await dependencies.dbService.syncDao.getSyncState();
      links = await dependencies.dbService.partnerDao.getLinks();
      alerts = await dependencies.dbService.partnerDao.getAlerts();
      openConflicts = await dependencies.dbService.syncDao.getOpenConflicts();
      diagnostics = await dependencies.dbService.syncDao.getDiagnostics();
      contextController.reconcileLinks(activeIncomingLinks);
      final active = contextController.activePartner;
      if (active != null) {
        await loadPartnerData(active.ownerUserId);
      }
    } catch (e) {
      errorMessage = 'could not load partner state: $e';
    } finally {
      hasLoaded = true;
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadPartnerData(String ownerUserId) async {
    final dao = dependencies.dbService.partnerDao;
    final medRows = await dao.getPartnerMedicines(ownerUserId);
    partnerMedicines = medRows.map(_medicineFromCacheRow).toList();

    final doseRows = await dao.getPartnerDoseLogs(ownerUserId);
    partnerDoseLogs = doseRows.map(_doseFromCacheRow).toList();

    final waterRows = await dao.getPartnerWaterLogs(ownerUserId);
    partnerWaterLogs = waterRows.map(_waterFromCacheRow).toList();

    partnerHydrationProfile = await dao.getPartnerHydrationProfile(ownerUserId);
    partnerProposals = await dao.getProposalsForOwner(ownerUserId);
    notifyListeners();
  }

  void clearRecoveryCode() {
    latestRecoveryCode = null;
    notifyListeners();
  }

  /// Resolves the device's IANA timezone ID via `flutter_timezone`, defaulting to `UTC`.
  Future<String> resolveDeviceTimezoneId() async {
    if (kIsWeb) return 'UTC';
    try {
      final info = await FlutterTimezone.getLocalTimezone()
          .timeout(const Duration(milliseconds: 500));
      final id = info.identifier.trim();
      return id.isEmpty ? 'UTC' : id;
    } on MissingPluginException {
      return 'UTC';
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Partner timezone lookup fallback to UTC: $e');
      }
      return 'UTC';
    }
  }

  Future<OptInResolution?> registerAccount({
    required String email,
    required String password,
    required String displayName,
    required String timezoneId,
    bool? uploadExistingLocalData,
  }) async {
    errorMessage = null;
    statusMessage = null;
    latestRecoveryCode = null;
    isSyncing = true;
    notifyListeners();
    try {
      final res = await dependencies.partnerApiClient.register(
        email: email,
        password: password,
        displayName: displayName,
        timezoneId: timezoneId,
      );
      latestRecoveryCode = res['recoveryCode'] as String?;
      final resolution = await dependencies.syncEngine.completeSignIn(
        verifyResponse: res,
        timezoneId: timezoneId,
        uploadExistingLocalData: uploadExistingLocalData,
      );
      if (resolution == OptInResolution.ready) {
        statusMessage = 'partner mode enabled; save your recovery code';
        await loadLocalState();
        unawaited(dependencies.partnerPushCoordinator.startIfOnline());
      }
      return resolution;
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
      return null;
    } catch (e) {
      errorMessage = 'account creation failed: $e';
      return null;
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

  Future<OptInResolution?> loginAccount({
    required String email,
    required String password,
    required String timezoneId,
    bool? mergeCustomLocalIntoCloud,
  }) async {
    errorMessage = null;
    statusMessage = null;
    isSyncing = true;
    notifyListeners();
    try {
      final res = await dependencies.partnerApiClient.login(
        email: email,
        password: password,
      );
      final resolution = await dependencies.syncEngine.completeSignIn(
        verifyResponse: res,
        timezoneId: timezoneId,
        mergeCustomLocalIntoCloud: mergeCustomLocalIntoCloud,
      );
      if (resolution == OptInResolution.ready) {
        statusMessage = 'partner mode enabled';
        await loadLocalState();
        unawaited(dependencies.partnerPushCoordinator.startIfOnline());
      }
      return resolution;
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
      return null;
    } catch (e) {
      errorMessage = 'sign-in failed: $e';
      return null;
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

  Future<String?> resetPasswordWithRecoveryCode({
    required String email,
    required String recoveryCode,
    required String newPassword,
  }) async {
    errorMessage = null;
    statusMessage = null;
    latestRecoveryCode = null;
    isSyncing = true;
    notifyListeners();
    try {
      final res = await dependencies.partnerApiClient.resetPassword(
        email: email,
        recoveryCode: recoveryCode,
        newPassword: newPassword,
      );
      latestRecoveryCode = res['recoveryCode'] as String?;
      statusMessage = 'password updated; save your new recovery code';
      return latestRecoveryCode;
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
      return null;
    } catch (e) {
      errorMessage = 'password reset failed: $e';
      return null;
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> syncNow() async {
    errorMessage = null;
    isSyncing = true;
    notifyListeners();
    try {
      await dependencies.syncEngine.syncAll();
      await loadLocalState();
      statusMessage = 'synced cleanly';
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
    } catch (e) {
      errorMessage = 'sync error: $e';
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

  Future<String?> createInviteCode() async {
    errorMessage = null;
    isSyncing = true;
    notifyListeners();
    try {
      final res = await dependencies.partnerApiClient.createInvite(
        idempotencyKey: _uuid.v4(),
      );
      latestInviteCode = res['code'] as String?;
      latestInviteExpiresAtMs = (res['expiresAtMs'] as num?)?.toInt();
      statusMessage = 'invite code expires in 10 minutes';
      return latestInviteCode;
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
      return null;
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

  Future<bool> claimInviteCode(String code) async {
    errorMessage = null;
    isSyncing = true;
    notifyListeners();
    try {
      await dependencies.partnerApiClient.claimInvite(
        code: code,
        idempotencyKey: _uuid.v4(),
      );
      await syncNow();
      statusMessage = 'request sent; awaiting owner approval';
      return true;
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
      return false;
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

  Future<bool> approveLink({
    required String linkId,
    required String applyMode,
    required PartnerScopes scopes,
  }) async {
    errorMessage = null;
    isSyncing = true;
    notifyListeners();
    try {
      await dependencies.partnerApiClient.approveLink(
        linkId: linkId,
        applyMode: applyMode,
        scopes: scopes.toJson(),
        idempotencyKey: _uuid.v4(),
      );
      await syncNow();
      return true;
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
      return false;
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

  Future<bool> updateLinkScopes({
    required String linkId,
    required String applyMode,
    required PartnerScopes scopes,
  }) async {
    try {
      await dependencies.partnerApiClient.patchLink(
        linkId: linkId,
        body: {'applyMode': applyMode, 'scopes': scopes.toJson()},
      );
      await syncNow();
      return true;
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> revokeLink(String linkId) async {
    try {
      await dependencies.partnerApiClient.revokeLink(linkId);
      await dependencies.dbService.partnerDao.revokeLinkLocally(linkId);
      await loadLocalState();
      statusMessage = 'partner link revoked';
      return true;
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> sendNudge({required String linkId, required String kind}) async {
    try {
      await dependencies.partnerApiClient.sendManualNudge(
        linkId: linkId,
        kind: kind,
        idempotencyKey: _uuid.v4(),
      );
      statusMessage = 'check-in nudge sent';
      notifyListeners();
      return true;
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> logDoseForPartner({
    required String ownerUserId,
    required String medicineId,
    required String action,
  }) async {
    try {
      await dependencies.partnerApiClient.logDoseForOwner(
        ownerUserId: ownerUserId,
        medicineId: medicineId,
        action: action,
        stockDelta: action == 'taken' ? -1 : 0,
        idempotencyKey: _uuid.v4(),
      );
      await syncNow();
      return true;
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> logWaterForPartner({
    required String ownerUserId,
    required int amountMl,
  }) async {
    try {
      await dependencies.partnerApiClient.logWaterForOwner(
        ownerUserId: ownerUserId,
        amountMl: amountMl,
        idempotencyKey: _uuid.v4(),
      );
      await syncNow();
      return true;
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> savePartnerMedicine({
    required String ownerUserId,
    String? existingMedId,
    required Map<String, dynamic> payload,
  }) async {
    try {
      if (existingMedId == null) {
        final res = await dependencies.partnerApiClient.createMedicine(
          ownerUserId: ownerUserId,
          body: payload,
          idempotencyKey: _uuid.v4(),
        );
        statusMessage = res['status'] == 'proposed'
            ? 'medicine proposal sent for approval'
            : 'medicine added';
      } else {
        final res = await dependencies.partnerApiClient.updateMedicine(
          ownerUserId: ownerUserId,
          medId: existingMedId,
          body: payload,
          idempotencyKey: _uuid.v4(),
        );
        statusMessage = res['status'] == 'proposed'
            ? 'edit proposal sent for approval'
            : 'medicine updated';
      }
      await syncNow();
      return true;
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deletePartnerMedicine({
    required String ownerUserId,
    required String medId,
    required int expectedRev,
  }) async {
    try {
      final res = await dependencies.partnerApiClient.deleteMedicine(
        ownerUserId: ownerUserId,
        medId: medId,
        expectedRev: expectedRev,
        idempotencyKey: _uuid.v4(),
      );
      statusMessage = res['status'] == 'proposed'
          ? 'delete proposal sent for approval'
          : 'medicine removed';
      await syncNow();
      return true;
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> savePartnerHydrationProfile({
    required String ownerUserId,
    required Map<String, dynamic> payload,
  }) async {
    try {
      final res = await dependencies.partnerApiClient.upsertHydrationProfile(
        ownerUserId: ownerUserId,
        body: payload,
        idempotencyKey: _uuid.v4(),
      );
      statusMessage = res['status'] == 'proposed'
          ? 'water schedule proposal sent'
          : 'water schedule updated';
      await syncNow();
      return true;
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> changeEmail({
    required String currentPassword,
    required String newEmail,
  }) async {
    errorMessage = null;
    try {
      final res = await dependencies.partnerApiClient.changeEmail(
        currentPassword: currentPassword,
        newEmail: newEmail,
      );
      final updatedEmail = (res['email'] as String?) ?? newEmail.trim().toLowerCase();
      syncState = syncState.copyWith(email: updatedEmail);
      await dependencies.dbService.syncDao.saveSyncState(syncState);
      statusMessage = 'email updated; other devices signed out';
      notifyListeners();
      return true;
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<int?> getPartnerMedicineServerRev(String ownerUserId, String medId) async {
    final rows = await dependencies.dbService.partnerDao.getPartnerMedicines(ownerUserId);
    for (final row in rows) {
      if (row['id'] == medId) {
        return (row['serverRev'] as num?)?.toInt() ?? 0;
      }
    }
    return null;
  }

  Future<bool> decideProposal({
    required String ownerUserId,
    required String proposalId,
    required String decision,
  }) async {
    try {
      await dependencies.partnerApiClient.decideProposal(
        ownerUserId: ownerUserId,
        proposalId: proposalId,
        decision: decision,
        idempotencyKey: _uuid.v4(),
      );
      await syncNow();
      return true;
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<void> loadAuditLogs(String ownerUserId) async {
    try {
      final res = await dependencies.partnerApiClient.listAuditLogs(ownerUserId);
      auditLogs = ((res['auditLogs'] as List?) ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      notifyListeners();
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
      notifyListeners();
    }
  }

  Future<void> resolveConflict({
    required SyncConflict conflict,
    required bool reapplyLocalDraft,
  }) async {
    if (reapplyLocalDraft) {
      final draft = json.decode(conflict.localDraftJson) as Map<String, dynamic>;
      draft['expectedRev'] = conflict.serverRev;
      if (conflict.entityType == 'medicine') {
        await dependencies.partnerApiClient.updateMedicine(
          ownerUserId: conflict.ownerUserId,
          medId: conflict.entityId,
          body: draft,
          idempotencyKey: _uuid.v4(),
        );
      } else {
        await dependencies.partnerApiClient.upsertHydrationProfile(
          ownerUserId: conflict.ownerUserId,
          body: draft,
          idempotencyKey: _uuid.v4(),
        );
      }
    }
    await dependencies.dbService.syncDao.resolveConflict(
      conflict.id,
      reapplyLocalDraft ? 'reapplied' : 'kept_server',
    );
    await syncNow();
  }

  Future<void> markAlertRead(String alertId) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await dependencies.dbService.partnerDao.markAlertRead(alertId, now);
    try {
      await dependencies.partnerApiClient.markAlertRead(alertId);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('markAlertRead remote sync deferred: $e');
      }
    }
    alerts = await dependencies.dbService.partnerDao.getAlerts();
    notifyListeners();
  }

  Future<void> leaveOnlineMode({required bool deleteCloudData}) async {
    isSyncing = true;
    errorMessage = null;
    notifyListeners();
    try {
      await dependencies.partnerPushCoordinator.stop();
      await dependencies.syncEngine.leaveOnlineMode(deleteCloudData: deleteCloudData);
      contextController.selectMe();
      await loadLocalState();
      statusMessage = deleteCloudData
          ? 'cloud account deleted; back in offline mode'
          : 'sync paused; cloud copy preserved';
    } on PartnerApiException catch (e) {
      errorMessage = e.message;
    } finally {
      isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> exportPartnerPdf(PartnerLink link) async {
    final profile = partnerHydrationProfile;
    const defaults = UserSettings();
    final settings = (profile ??
            HydrationProfile(
              ownerUserId: link.ownerUserId,
              bodyWeightKg: defaults.bodyWeightKg,
              calorieTarget: defaults.calorieTarget,
              activityLevel: defaults.activityLevel,
              wakeTime: defaults.wakeTime,
              sleepTime: defaults.sleepTime,
              breakfastTime: defaults.breakfastTime,
              lunchTime: defaults.lunchTime,
              dinnerTime: defaults.dinnerTime,
              timezoneId: link.peerTimezoneId,
              lastModifiedByUserId: link.ownerUserId,
              updatedAtMs: 0,
            ))
        .toScheduleSettings();
    final takenCount = partnerDoseLogs.where((d) => d.action == 'taken').length;
    final totalDoses = partnerDoseLogs.length;
    final score = totalDoses > 0 ? ((takenCount / totalDoses) * 100).round() : null;
    await dependencies.clinicalReportService.previewOrPrintReport(
      medicines: partnerMedicines,
      doseLogs: partnerDoseLogs,
      adherence: {
        'score': score,
        'taken': takenCount,
        'total': totalDoses,
        'ownerLabel': '${link.peerDisplayName} (${link.peerTimezoneId})',
      },
      settings: settings,
    );
  }

  Future<String> copyRedactedDiagnostics() async {
    final buffer = StringBuffer()
      ..writeln('Jal-Aushadhi Partner Sync Diagnostics (Redacted)')
      ..writeln('Mode: ${syncState.mode} (paused=${syncState.syncPaused})')
      ..writeln('Last Cursor Rev: ${syncState.lastCursorRev}')
      ..writeln('Active Links: $activeLinkCount');
    for (final entry in diagnostics.take(25)) {
      buffer.writeln(
        '- [${entry.category}] ${entry.statusCode ?? '-'} ${entry.summary}',
      );
    }
    final text = buffer.toString();
    await Clipboard.setData(ClipboardData(text: text));
    statusMessage = 'redacted sync diagnostics copied';
    notifyListeners();
    return text;
  }

  Medicine _medicineFromCacheRow(Map<String, dynamic> row) {
    final createdMs = (row['createdAtMs'] as num?)?.toInt() ?? 0;
    return Medicine(
      id: row['id'] as String,
      name: row['name'] as String,
      dosage: row['dosage'] as String,
      unit: (row['unit'] as String?) ?? 'mg',
      format: (row['format'] as String?) ?? 'pill',
      scheduledTime:
          (row['scheduledTime'] as String?) ?? const UserSettings().breakfastTime,
      foodTiming: (row['foodTiming'] as String?) ?? 'after food',
      frequency: (row['frequency'] as String?) ?? 'daily',
      currentStock: (row['currentStock'] as num?)?.toInt() ?? 0,
      refillThreshold: (row['refillThreshold'] as num?)?.toInt() ?? 7,
      totalQuantity: (row['totalQuantity'] as num?)?.toInt() ?? 30,
      isActive: ((row['isActive'] as num?)?.toInt() ?? 1) == 1,
      isCritical: ((row['isCritical'] as num?)?.toInt() ?? 0) == 1,
      instructions: (row['instructions'] as String?) ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdMs, isUtc: true).toLocal(),
    );
  }

  DoseLog _doseFromCacheRow(Map<String, dynamic> row) {
    final tsMs = (row['timestampMs'] as num?)?.toInt() ?? 0;
    return DoseLog(
      id: row['id'] as String,
      medicineId: row['medicineId'] as String,
      medicineName: row['medicineName'] as String,
      dosage: row['dosage'] as String,
      unit: row['unit'] as String,
      action: row['action'] as String,
      timestamp: DateTime.fromMillisecondsSinceEpoch(tsMs, isUtc: true).toLocal(),
      notes: row['notes'] as String?,
    );
  }

  WaterLog _waterFromCacheRow(Map<String, dynamic> row) {
    final tsMs = (row['timestampMs'] as num?)?.toInt() ?? 0;
    return WaterLog(
      id: row['id'] as String,
      amountMl: (row['amountMl'] as num?)?.toInt() ?? 0,
      timestamp: DateTime.fromMillisecondsSinceEpoch(tsMs, isUtc: true).toLocal(),
      mealContext: (row['mealContext'] as String?) ?? 'interval',
    );
  }
}
