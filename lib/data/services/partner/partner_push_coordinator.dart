import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../repositories/settings_repository.dart';
import '../local_db_service.dart';
import 'partner_api_client.dart';
import 'partner_notification_dispatcher.dart';
import 'partner_push_transport.dart';
import 'sync_engine.dart';

/// Connects opt-in Partner Mode push registration (FID) and opaque wakeup alerts.
class PartnerPushCoordinator {
  PartnerPushCoordinator({
    required LocalDbService dbService,
    required SettingsRepository settingsRepo,
    required PartnerApiClient apiClient,
    required SyncEngine syncEngine,
    required PartnerPushTransport pushTransport,
    required PartnerNotificationDispatcher notificationDispatcher,
  })  : _db = dbService,
        _settingsRepo = settingsRepo,
        _api = apiClient,
        _syncEngine = syncEngine,
        _pushTransport = pushTransport,
        _dispatcher = notificationDispatcher;

  final LocalDbService _db;
  final SettingsRepository _settingsRepo;
  final PartnerApiClient _api;
  final SyncEngine _syncEngine;
  final PartnerPushTransport _pushTransport;
  final PartnerNotificationDispatcher _dispatcher;

  StreamSubscription<String>? _registrationSub;
  StreamSubscription<PartnerWakeupEvent>? _wakeupSub;
  String? _lastUploadedFid;
  bool _starting = false;
  bool _active = false;

  /// Initializes push listeners and uploads the current FID only when Online Mode is active.
  Future<void> startIfOnline() async {
    if (_starting || _active) return;
    _starting = true;
    try {
      final state = await _db.syncDao.getSyncState();
      if (!state.isOnlineMode) return;

      _registrationSub = _pushTransport.onRegistrationChanged.listen(
        (fid) => unawaited(_uploadFid(fid)),
      );
      _wakeupSub = _pushTransport.onWakeup.listen(
        (event) => unawaited(handleWakeup(event)),
      );
      _active = true;

      await _pushTransport.initialize();
      final fid = await _pushTransport.getToken();
      if (fid != null && fid.trim().isNotEmpty) {
        await _uploadFid(fid);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('PartnerPushCoordinator startIfOnline failed: $e');
      }
      await stop();
    } finally {
      _starting = false;
    }
  }

  Future<void> _uploadFid(String rawFid) async {
    final fid = rawFid.trim();
    if (fid.isEmpty || fid == _lastUploadedFid) return;
    try {
      final state = await _db.syncDao.getSyncState();
      if (!state.isOnlineMode) return;
      await _api.updateDevicePushToken(fid);
      _lastUploadedFid = fid;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('PartnerPushCoordinator FID upload deferred: $e');
      }
    }
  }

  /// Pulls synced alerts after an opaque wakeup and shows a local notification if unmuted.
  @visibleForTesting
  Future<void> handleWakeup(PartnerWakeupEvent event) async {
    try {
      final state = await _db.syncDao.getSyncState();
      if (!state.isOnlineMode) return;

      await _syncEngine.syncAll();

      final link = await _db.partnerDao.findLinkForOwner(event.ownerUserId);
      if (link?.receiverMuted == true) return;

      final alerts = await _db.partnerDao.getAlerts();
      final match = alerts.where((a) => a.id == event.alertId).firstOrNull;
      if (match == null || !match.isUnread) return;

      final settings = await _settingsRepo.getSettings();
      await _dispatcher.showPartnerAlert(
        match,
        receiverPriority: link?.receiverPriority ?? 'standard',
        redactSensitiveContent: settings.biometricLockEnabled,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('PartnerPushCoordinator handleWakeup failed: $e');
      }
    }
  }

  /// Cancels active push subscriptions when leaving Online Mode or tearing down the shell.
  Future<void> stop() async {
    _active = false;
    _lastUploadedFid = null;
    await _registrationSub?.cancel();
    _registrationSub = null;
    await _wakeupSub?.cancel();
    _wakeupSub = null;
  }
}
