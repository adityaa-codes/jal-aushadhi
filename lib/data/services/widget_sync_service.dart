import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/di/app_dependencies.dart';
import '../../core/platform/runtime_platform.dart';
import '../../domain/models/clock_time.dart';
import '../../domain/models/medicine.dart';
import '../../domain/models/dose_log.dart';
import '../../domain/models/water_log.dart';
import '../../domain/models/user_settings.dart';
import 'hydration_schedule_service.dart';
import 'local_db_service.dart';

@pragma('vm:entry-point')
Future<void> homeWidgetBackgroundCallback(Uri? uri) async {
  if (uri == null) return;
  final deps = AppDependencies.createDefault();
  try {
    await dispatchHomeWidgetUri(deps, uri);
  } catch (e) {
    if (kDebugMode) {
      debugPrint('Widget background callback error: $e');
    }
  } finally {
    await deps.dbService.closeDatabase();
  }
}

/// Processes a native home widget action URI against an explicit [AppDependencies] container.
Future<void> dispatchHomeWidgetUri(AppDependencies deps, Uri uri) async {
  if (uri.host == 'log_water' || uri.path.contains('log_water')) {
    final amount = int.tryParse(uri.queryParameters['amount'] ?? '250') ?? 250;
    final now = DateTime.now();
    final log = WaterLog(
      id: const Uuid().v4(),
      amountMl: amount,
      timestamp: now,
      mealContext: 'widget-quick-log',
    );
    await deps.dbService.insertWaterLog(log);
    await deps.notificationService.cancelInactivityNudge();
    final settings = await deps.dbService.getUserSettings();
    final todayLogs = await deps.dbService.getWaterLogsForDate(now);
    await deps.notificationService.scheduleAllWaterCadence(settings, todayLogs);
    await deps.widgetSyncService.syncWidgets();
  } else if (uri.host == 'log_med' || uri.path.contains('log_med')) {
    final medId = uri.queryParameters['med_id'];
    if (medId != null && medId.isNotEmpty) {
      final medicines = await deps.dbService.getMedicines();
      final match = medicines.where((m) => m.id == medId).toList();
      if (match.isNotEmpty) {
        final targetAction = uri.queryParameters['action'] ?? 'taken';
        await deps.medicineRepo.toggleDose(match.first, targetAction);
      }
    }
  } else if (uri.host == 'refresh_widgets' ||
      uri.path.contains('refresh_widgets')) {
    await deps.widgetSyncService.syncWidgets();
  }
}

typedef WidgetDataWriter = Future<void> Function(String key, Object? value);
typedef WidgetUpdater = Future<void> Function(String androidName);

class WidgetSyncService {
  final LocalDbService _db;
  final HydrationScheduleService _schedule;
  final bool? _isTestOverride;
  final WidgetDataWriter? _writeDataOverride;
  final WidgetUpdater? _updateWidgetOverride;

  WidgetSyncService({
    required LocalDbService dbService,
    required HydrationScheduleService scheduleService,
    bool? isTestOverride,
    WidgetDataWriter? writeDataOverride,
    WidgetUpdater? updateWidgetOverride,
  }) : _db = dbService,
       _schedule = scheduleService,
       _isTestOverride = isTestOverride,
       _writeDataOverride = writeDataOverride,
       _updateWidgetOverride = updateWidgetOverride;

  static const String waterWidgetProvider = 'WaterWidgetProvider';
  static const String scheduleWidgetProvider = 'ScheduleWidgetProvider';

  bool get isTest => _isTestOverride ?? RuntimePlatform.isTestEnvironment;
  bool get _hasTestWriters =>
      _writeDataOverride != null && _updateWidgetOverride != null;
  bool get _canSyncWidgets =>
      _hasTestWriters || (!isTest && RuntimePlatform.supportsHomeWidgets);

  Future<void> _saveData(String key, Object? value) {
    final writer = _writeDataOverride;
    if (writer != null) return writer(key, value);
    return HomeWidget.saveWidgetData(key, value);
  }

  Future<void> _updateWidget(String androidName) {
    final updater = _updateWidgetOverride;
    if (updater != null) return updater(androidName);
    return HomeWidget.updateWidget(androidName: androidName);
  }

  Future<void> init() async {
    if (!_canSyncWidgets) return;
    try {
      await HomeWidget.registerInteractivityCallback(homeWidgetBackgroundCallback);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error registering home_widget callback: $e');
      }
    }
  }

  /// Refreshes all Home Screen widgets with latest water, medicines, and daily schedule
  Future<void> syncWidgets() => syncWidgetsAt();

  /// Refreshes all Home Screen widgets using [now] as the evaluation clock.
  @visibleForTesting
  Future<void> syncWidgetsAt({DateTime? now}) async {
    if (!_canSyncWidgets) return;
    try {
      final referenceNow = now ?? DateTime.now();
      final settings = await _db.getUserSettings();
      final todayLogs = await _db.getWaterLogsForDate(referenceNow);
      final medicines = await _db.getMedicines();
      final doseLogs = await _db.getDoseLogs(date: referenceNow);

      await _syncWaterWidget(settings, todayLogs, referenceNow);
      await _syncScheduleWidget(
        settings,
        todayLogs,
        medicines,
        doseLogs,
        referenceNow,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error syncing widgets: $e');
      }
    }
  }

  Future<void> _syncWaterWidget(
    UserSettings settings,
    List<WaterLog> todayLogs,
    DateTime now,
  ) async {
    final targetMl = settings.effectiveDailyTargetMl;
    final currentMl = todayLogs.fold<int>(0, (sum, l) => sum + l.amountMl);
    final percent = targetMl > 0 ? ((currentMl / targetMl) * 100).round().clamp(0, 100) : 0;

    final smartSlots = _schedule.generateSchedule(
      settings: settings,
      todayLogs: todayLogs,
      referenceDate: now,
    );

    final nextSlot = _schedule.getNextUpcomingSlot(smartSlots, now);
    final goalReached = targetMl > 0 && currentMl >= targetMl;
    final hasNextDrink =
        !goalReached && nextSlot != null && nextSlot.recommendedMl > 0;

    final nextTime = hasNextDrink ? nextSlot.scheduledTime : '--:--';
    final nextAmount = hasNextDrink ? '${nextSlot.recommendedMl} ml' : 'target met';
    final nextLabel =
        hasNextDrink ? nextSlot.label : (goalReached ? 'daily goal met' : 'on track');

    final formatter = NumberFormat('#,###');

    await _saveData('water_current', formatter.format(currentMl));
    await _saveData('water_target', formatter.format(targetMl));
    await _saveData('water_progress_percent', percent);
    await _saveData('water_next_time', nextTime);
    await _saveData('water_next_amount', nextAmount);
    await _saveData('water_next_label', nextLabel);

    await _updateWidget(waterWidgetProvider);
  }

  Future<void> _syncScheduleWidget(
    UserSettings settings,
    List<WaterLog> todayLogs,
    List<Medicine> medicines,
    List<DoseLog> doseLogs,
    DateTime now,
  ) async {
    final targetMl = settings.effectiveDailyTargetMl;
    final currentMl = todayLogs.fold<int>(0, (sum, l) => sum + l.amountMl);
    final scheduledMeds = medicines.where((m) => m.isScheduledOn(now)).toList();
    final scheduledIds = scheduledMeds.map((m) => m.id).toSet();
    final takenMedsCount = doseLogs
        .where((d) => d.action.toLowerCase() == 'taken' && scheduledIds.contains(d.medicineId))
        .map((d) => d.medicineId)
        .toSet()
        .length;

    final formatter = NumberFormat('#,###');
    final dateStr = DateFormat('EEE, MMM d').format(now).toUpperCase();
    final summaryStr = '💧 ${formatter.format(currentMl)}/${formatter.format(targetMl)} ml · 💊 $takenMedsCount/${scheduledMeds.length} Meds';

    // Build unified daily timeline items
    final timelineItems = <_TimelineItem>[];

    // 1. Add Today's Scheduled Medicines
    for (final med in scheduledMeds) {
      final dt = ClockTime.parse(med.scheduledTime).onDate(now);

      final matchingLog = doseLogs.cast<DoseLog?>().firstWhere(
        (dl) => dl?.medicineId == med.id,
        orElse: () => null,
      );

      String status = 'UPCOMING';
      if (matchingLog != null) {
        if (matchingLog.action == 'taken') status = 'TAKEN ✓';
        if (matchingLog.action == 'skip') status = 'SKIPPED';
        if (matchingLog.action == 'snooze') status = 'SNOOZED';
      } else if (dt.isBefore(now.subtract(const Duration(minutes: 30)))) {
        status = 'OVERDUE';
      }

      final isDone = matchingLog?.action == 'taken';
      final actionLabel = isDone ? '✓' : 'Take';
      final actionUri = 'jalaushadhi://log_med?med_id=${med.id}&action=taken';

      timelineItems.add(_TimelineItem(
        time: dt,
        timeStr: med.scheduledTime,
        title: '${med.name} ${med.dosage}${med.unit}',
        subtitle: med.foodTiming,
        status: status,
        type: 'med',
        isDone: isDone,
        actionLabel: actionLabel,
        actionUri: actionUri,
      ));
    }

    // 2. Add Water cadence slots
    final smartSlots = _schedule.generateSchedule(
      settings: settings,
      todayLogs: todayLogs,
      referenceDate: now,
    );

    for (final slot in smartSlots) {
      if (slot.isBuffer) {
        timelineItems.add(_TimelineItem(
          time: slot.time,
          timeStr: slot.scheduledTime,
          title: slot.bufferLabel ?? 'Digestion Pause',
          subtitle: 'Meal separation buffer',
          status: 'PAUSE',
          type: 'pause',
          isDone: !slot.time
              .add(Duration(minutes: settings.pauseAfterMealMinutes))
              .isAfter(now),
          actionLabel: '',
          actionUri: '',
        ));
      } else {
        final isDone = slot.isLogged;
        final isMissed = slot.isMissed;
        final canDrinkNow = !isDone && slot.recommendedMl > 0;
        final actionLabel = isDone
            ? '✓'
            : (canDrinkNow ? (isMissed ? 'Catch up' : 'Drink') : '');
        final actionUri = canDrinkNow
            ? 'jalaushadhi://log_water?amount=${slot.recommendedMl}'
            : '';

        String status;
        if (slot.isLogged) {
          status = 'DRANK ✓';
        } else if (slot.isMissed) {
          status = 'MISSED';
        } else if (slot.isCatchUp) {
          status = 'CATCH-UP';
        } else {
          status = 'UPCOMING';
        }

        timelineItems.add(_TimelineItem(
          time: slot.time,
          timeStr: slot.scheduledTime,
          title: 'Water ${slot.recommendedMl}ml',
          subtitle: slot.label,
          status: status,
          type: 'water',
          isDone: isDone,
          actionLabel: actionLabel,
          actionUri: actionUri,
        ));
      }
    }

    // Sort timeline by scheduled time
    timelineItems.sort((a, b) => a.time.compareTo(b.time));

    // Save summary header
    await _saveData('schedule_date', dateStr);
    await _saveData('schedule_summary', summaryStr);

    // Save up to 4 upcoming/pending preview items from `now`
    final cutoff = now.subtract(const Duration(minutes: 30));
    final activeItems = timelineItems
        .where((item) => !item.time.isBefore(cutoff) || !item.isDone)
        .toList();
    final previewItems = (activeItems.isNotEmpty ? activeItems : timelineItems).take(4).toList();
    await _saveData('schedule_count', previewItems.length);

    for (int i = 0; i < 4; i++) {
      final index = i + 1;
      if (i < previewItems.length) {
        final item = previewItems[i];
        final prefix = item.type == 'med' ? '💊' : (item.type == 'water' ? '💧' : '🍽️');
        await _saveData('schedule_item_${index}_time', item.timeStr);
        await _saveData('schedule_item_${index}_title', '$prefix ${item.title}');
        await _saveData('schedule_item_${index}_sub', item.subtitle);
        await _saveData('schedule_item_${index}_status', item.status);
        await _saveData('schedule_item_${index}_type', item.type);
        await _saveData('schedule_item_${index}_is_done', item.isDone);
        await _saveData('schedule_item_${index}_action_label', item.actionLabel);
        await _saveData('schedule_item_${index}_action_uri', item.actionUri);
      } else {
        await _saveData('schedule_item_${index}_time', '');
        await _saveData('schedule_item_${index}_title', '');
        await _saveData('schedule_item_${index}_sub', '');
        await _saveData('schedule_item_${index}_status', '');
        await _saveData('schedule_item_${index}_type', '');
        await _saveData('schedule_item_${index}_is_done', false);
        await _saveData('schedule_item_${index}_action_label', '');
        await _saveData('schedule_item_${index}_action_uri', '');
      }
    }

    await _updateWidget(scheduleWidgetProvider);
  }
}

class _TimelineItem {
  final DateTime time;
  final String timeStr;
  final String title;
  final String subtitle;
  final String status;
  final String type;
  final bool isDone;
  final String actionLabel;
  final String actionUri;

  _TimelineItem({
    required this.time,
    required this.timeStr,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.type,
    this.isDone = false,
    this.actionLabel = '',
    this.actionUri = '',
  });
}
