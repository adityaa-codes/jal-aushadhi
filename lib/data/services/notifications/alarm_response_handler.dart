import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../../domain/models/medicine.dart';
import '../../repositories/water_repository.dart';
import '../local_db_service.dart';
import '../vibration_service.dart';
import '../widget_sync_service.dart';
import 'alarm_scheduler.dart';
import 'notification_bootstrap.dart';

typedef DoseActionHandler = Future<void> Function(
  Medicine med,
  String targetAction, {
  int snoozeMinutes,
});

typedef RefillStockHandler = Future<void> Function(Medicine med);

/// Target tab inside the app shell requested by tapping a notification body.
enum NotificationTargetTab { today, meds, water }

/// Parsed destination payload recorded when a user taps a notification body or launches via alert.
class NotificationNavigationRoute {
  final NotificationTargetTab tab;
  final String? medicineId;
  final int? waterMl;

  const NotificationNavigationRoute({
    required this.tab,
    this.medicineId,
    this.waterMl,
  });
}

/// Processes foreground, background, and cold-launch notification responses and action buttons.
class AlarmResponseHandler {
  final FlutterLocalNotificationsPlugin _plugin;
  final LocalDbService _db;
  final VibrationService _vibration;
  final WidgetSyncService _widgetSync;
  final WaterRepository _waterRepo;
  final AlarmScheduler _scheduler;
  final NotificationBootstrap _bootstrap;
  final DoseActionHandler? _onDoseAction;
  final RefillStockHandler? _onRefillStock;

  final StreamController<NotificationNavigationRoute> _routeController =
      StreamController<NotificationNavigationRoute>.broadcast();
  NotificationNavigationRoute? _pendingRoute;

  AlarmResponseHandler({
    required FlutterLocalNotificationsPlugin plugin,
    required LocalDbService dbService,
    required VibrationService vibrationService,
    required WidgetSyncService widgetSyncService,
    required WaterRepository waterRepo,
    required AlarmScheduler scheduler,
    required NotificationBootstrap bootstrap,
    DoseActionHandler? onDoseAction,
    RefillStockHandler? onRefillStock,
  })  : _plugin = plugin,
        _db = dbService,
        _vibration = vibrationService,
        _widgetSync = widgetSyncService,
        _waterRepo = waterRepo,
        _scheduler = scheduler,
        _bootstrap = bootstrap,
        _onDoseAction = onDoseAction,
        _onRefillStock = onRefillStock;

  Stream<NotificationNavigationRoute> get navigationStream => _routeController.stream;

  NotificationNavigationRoute? consumePendingNavigation() {
    final pending = _pendingRoute;
    _pendingRoute = null;
    return pending;
  }

  void _emitOrQueueRoute(NotificationNavigationRoute route) {
    if (_routeController.hasListener && !_routeController.isClosed) {
      _pendingRoute = null;
      _routeController.add(route);
    } else {
      _pendingRoute = route;
    }
  }

  /// Checks whether the app launched from a tapped notification and queues or emits its destination route.
  Future<NotificationNavigationRoute?> checkAppLaunchNavigation() async {
    try {
      await _bootstrap.ensureInitialized();
      final details = await _plugin.getNotificationAppLaunchDetails();
      final response = details?.notificationResponse;
      if (details?.didNotificationLaunchApp != true || response == null) {
        return null;
      }
      final route = parseNavigationRoute(response.payload);
      if (route != null) {
        _emitOrQueueRoute(route);
      }
      return route;
    } on MissingPluginException {
      return null;
    } on UnimplementedError {
      return null;
    } catch (e) {
      _bootstrap.logNonTestError('checkAppLaunchNavigation', e);
      return null;
    }
  }

  /// Parses snooze minutes cleanly from notification action IDs or structured data.
  static int extractSnoozeMinutes(
    NotificationResponse response, {
    required int defaultMinutes,
  }) {
    final dataMinutes = response.data['snoozeMinutes'];
    if (dataMinutes is int && dataMinutes > 0) return dataMinutes;
    final actionId = response.actionId ?? '';
    final digitMatch = RegExp(r'_(\d+)m?$').firstMatch(actionId);
    if (digitMatch != null) {
      final parsed = int.tryParse(digitMatch.group(1)!);
      if (parsed != null && parsed > 0) return parsed;
    }
    return defaultMinutes;
  }

  /// Parses a notification payload into an internal shell route destination.
  static NotificationNavigationRoute? parseNavigationRoute(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    if (payload.startsWith('water_')) {
      final parts = payload.split('_');
      final ml = parts.length > 1 ? int.tryParse(parts[1]) : null;
      return NotificationNavigationRoute(
        tab: NotificationTargetTab.water,
        waterMl: ml,
      );
    }
    if (payload.startsWith('vault_') || payload.startsWith('alert_')) {
      return const NotificationNavigationRoute(tab: NotificationTargetTab.today);
    }
    return NotificationNavigationRoute(
      tab: NotificationTargetTab.meds,
      medicineId: payload,
    );
  }

  /// Handles foreground/background notification action buttons and notification body taps.
  Future<void> processNotificationResponse(NotificationResponse response) async {
    await _bootstrap.ensureInitialized();
    final actionId = response.actionId;

    // Body taps never auto-dismiss ongoing alarms or log intake; they queue destination routing.
    if (actionId == null || actionId.isEmpty) {
      final route = parseNavigationRoute(response.payload);
      if (route != null) {
        _emitOrQueueRoute(route);
      }
      return;
    }

    if (actionId == 'action_dismiss') {
      if (response.id != null) {
        try {
          await _plugin.cancel(id: response.id!);
        } on MissingPluginException {
          // Expected in unit test environments without platform channels.
        } catch (e) {
          _bootstrap.logNonTestError('action_dismiss', e);
        }
      }
      return;
    }

    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;

    try {
      final settings = await _db.getUserSettings();
      _vibration.setEnabled(settings.hapticsEnabled);

      if (payload.startsWith('water_')) {
        final parts = payload.split('_');
        final ml = parts.length > 1 ? (int.tryParse(parts[1]) ?? 250) : 250;
        final label = parts.length > 2 ? parts.sublist(2).join('_') : 'cadence';

        if (actionId == 'action_drink_water') {
          await _waterRepo.logWater(ml, mealContext: '$label (notification)');
          await _scheduler.cancelInactivityNudge();
          unawaited(_vibration.tap());
          final todayLogs = await _db.getWaterLogsForDate(DateTime.now());
          await _scheduler.scheduleAllWaterCadence(settings, todayLogs);
          await _widgetSync.syncWidgets();
        } else if (actionId == 'action_snooze_water' ||
            actionId.startsWith('action_snooze')) {
          final minutes = extractSnoozeMinutes(response, defaultMinutes: 15);
          await _scheduler.scheduleWaterSnoozeAlert(
            ml: ml,
            label: label,
            minutes: minutes,
            soundEnabled: settings.soundEnabled,
          );
          unawaited(_vibration.selection());
        }
        return;
      }

      final meds = await _db.getMedicines();
      final med = meds
          .cast<Medicine?>()
          .firstWhere((m) => m?.id == payload, orElse: () => null);
      if (med == null) return;

      if (actionId == 'action_refill') {
        final onRefillStock = _onRefillStock;
        if (onRefillStock != null) {
          await onRefillStock(med);
        } else {
          final updated = await _db.refillMedicineStockTransaction(
            med.id,
            med.effectiveRefillSize,
          );
          if (updated != null && (!updated.isLowStock || !updated.isActive)) {
            await _scheduler.cancelLowStockAlert(updated.id);
          }
          await _widgetSync.syncWidgets();
        }
        unawaited(_vibration.tap());
        return;
      }

      final onDoseAction = _onDoseAction;
      if (onDoseAction == null) return;

      if (actionId == 'action_take') {
        await onDoseAction(med, 'taken');
        unawaited(_vibration.tap());
      } else if (actionId.startsWith('action_snooze')) {
        final minutes = extractSnoozeMinutes(response, defaultMinutes: 30);
        await onDoseAction(med, 'snooze', snoozeMinutes: minutes);
        unawaited(_vibration.selection());
      } else if (actionId == 'action_skip') {
        await onDoseAction(med, 'skip');
      }
    } catch (e) {
      _bootstrap.logNonTestError('processNotificationResponse', e);
    }
  }
}
