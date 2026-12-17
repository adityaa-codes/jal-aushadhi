import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/platform/runtime_platform.dart';
import '../../domain/models/medicine.dart';
import '../../domain/models/dose_log.dart';
import '../../domain/models/water_log.dart';
import '../../domain/models/user_settings.dart';
import '../repositories/medicine_repository.dart';
import 'hydration_schedule_service.dart';
import 'local_db_service.dart';
import 'notification_service.dart';

@pragma('vm:entry-point')
Future<void> homeWidgetBackgroundCallback(Uri? uri) async {
  if (uri == null) return;
  try {
    if (uri.host == 'log_water' || uri.path.contains('log_water')) {
      final amount = int.tryParse(uri.queryParameters['amount'] ?? '250') ?? 250;
      final now = DateTime.now();
      final log = WaterLog(
        id: const Uuid().v4(),
        amountMl: amount,
        timestamp: now,
        mealContext: 'widget-quick-log',
      );
      await LocalDbService.instance.insertWaterLog(log);
      await NotificationService.instance.cancelInactivityNudge();
      final settings = await LocalDbService.instance.getUserSettings();
      final todayLogs = await LocalDbService.instance.getWaterLogsForDate(now);
      await NotificationService.instance.scheduleAllWaterCadence(settings, todayLogs);
      await WidgetSyncService.instance.syncWidgets();
    } else if (uri.host == 'log_med' || uri.path.contains('log_med')) {
      final medId = uri.queryParameters['med_id'];
      if (medId != null && medId.isNotEmpty) {
        final medicines = await LocalDbService.instance.getMedicines();
        final match = medicines.where((m) => m.id == medId).toList();
        if (match.isNotEmpty) {
          final targetAction = uri.queryParameters['action'] ?? 'taken';
          await MedicineRepository.instance.toggleDose(match.first, targetAction);
        }
      }
    }
  } catch (e) {
    if (kDebugMode) {
      debugPrint('Widget background callback error: $e');
    }
  }
}

class WidgetSyncService {
  static WidgetSyncService instance = WidgetSyncService();

  final LocalDbService? _dbService;
  final HydrationScheduleService? _scheduleService;
  final bool? _isTestOverride;

  WidgetSyncService({
    LocalDbService? dbService,
    HydrationScheduleService? scheduleService,
    bool? isTestOverride,
  })  : _dbService = dbService,
        _scheduleService = scheduleService,
        _isTestOverride = isTestOverride;

  LocalDbService get _db => _dbService ?? LocalDbService.instance;
  HydrationScheduleService get _schedule => _scheduleService ?? HydrationScheduleService.instance;

  static const String waterWidgetProvider = 'WaterWidgetProvider';
  static const String scheduleWidgetProvider = 'ScheduleWidgetProvider';

  bool get isTest => _isTestOverride ?? RuntimePlatform.isTestEnvironment;
  bool get _canSyncWidgets => !isTest && RuntimePlatform.supportsHomeWidgets;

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
  Future<void> syncWidgets() async {
    if (!_canSyncWidgets) return;
    try {
      final now = DateTime.now();
      final settings = await _db.getUserSettings();
      final todayLogs = await _db.getWaterLogsForDate(now);
      final medicines = await _db.getMedicines();
      final doseLogs = await _db.getDoseLogs(date: now);

      await _syncWaterWidget(settings, todayLogs, now);
      await _syncScheduleWidget(settings, todayLogs, medicines, doseLogs, now);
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
    final remainingMl = (targetMl - currentMl).clamp(0, targetMl);

    final smartSlots = _schedule.generateSchedule(
      settings: settings,
      todayLogs: todayLogs,
      referenceDate: now,
    );

    final nextSlot = _schedule.getNextUpcomingSlot(smartSlots, now);

    final nextTime = nextSlot?.scheduledTime ?? '--:--';
    final nextAmount = nextSlot != null ? '${nextSlot.recommendedMl} ml' : 'target met';
    final nextLabel = nextSlot?.label ?? 'on track';

    final formatter = NumberFormat('#,###');

    await HomeWidget.saveWidgetData<String>('water_current', formatter.format(currentMl));
    await HomeWidget.saveWidgetData<String>('water_target', formatter.format(targetMl));
    await HomeWidget.saveWidgetData<int>('water_current_int', currentMl);
    await HomeWidget.saveWidgetData<int>('water_target_int', targetMl);
    await HomeWidget.saveWidgetData<int>('water_progress_percent', percent);
    await HomeWidget.saveWidgetData<String>('water_remaining', '${formatter.format(remainingMl)} ml left');
    await HomeWidget.saveWidgetData<String>('water_next_time', nextTime);
    await HomeWidget.saveWidgetData<String>('water_next_amount', nextAmount);
    await HomeWidget.saveWidgetData<String>('water_next_label', nextLabel);
    await HomeWidget.saveWidgetData<String>('water_status_line', '${formatter.format(currentMl)} / ${formatter.format(targetMl)} ml ($percent%)');

    await HomeWidget.updateWidget(androidName: waterWidgetProvider);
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
      final parts = med.scheduledTime.split(':');
      final h = int.tryParse(parts[0]) ?? 8;
      final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
      final dt = DateTime(now.year, now.month, now.day, h, m);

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
          isDone: slot.time.isBefore(now),
          actionLabel: '',
          actionUri: '',
        ));
      } else {
        final isDone = slot.isLogged;
        final isMissed = slot.isMissed;
        final actionLabel = isDone ? '✓' : (isMissed ? 'Catch up' : 'Drink');
        final actionUri = 'jalaushadhi://log_water?amount=${slot.recommendedMl}';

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
    await HomeWidget.saveWidgetData<String>('schedule_date', dateStr);
    await HomeWidget.saveWidgetData<String>('schedule_summary', summaryStr);

    // Save up to 4 upcoming/pending preview items from `now`
    final cutoff = now.subtract(const Duration(minutes: 30));
    final activeItems = timelineItems
        .where((item) => !item.time.isBefore(cutoff) || !item.isDone)
        .toList();
    final previewItems = (activeItems.isNotEmpty ? activeItems : timelineItems).take(4).toList();
    await HomeWidget.saveWidgetData<int>('schedule_count', previewItems.length);

    for (int i = 0; i < 4; i++) {
      final index = i + 1;
      if (i < previewItems.length) {
        final item = previewItems[i];
        final prefix = item.type == 'med' ? '💊' : (item.type == 'water' ? '💧' : '🍽️');
        await HomeWidget.saveWidgetData<String>('schedule_item_${index}_time', item.timeStr);
        await HomeWidget.saveWidgetData<String>('schedule_item_${index}_title', '$prefix ${item.title}');
        await HomeWidget.saveWidgetData<String>('schedule_item_${index}_sub', item.subtitle);
        await HomeWidget.saveWidgetData<String>('schedule_item_${index}_status', item.status);
        await HomeWidget.saveWidgetData<String>('schedule_item_${index}_type', item.type);
        await HomeWidget.saveWidgetData<bool>('schedule_item_${index}_is_done', item.isDone);
        await HomeWidget.saveWidgetData<String>('schedule_item_${index}_action_label', item.actionLabel);
        await HomeWidget.saveWidgetData<String>('schedule_item_${index}_action_uri', item.actionUri);
      } else {
        await HomeWidget.saveWidgetData<String>('schedule_item_${index}_time', '');
        await HomeWidget.saveWidgetData<String>('schedule_item_${index}_title', '');
        await HomeWidget.saveWidgetData<String>('schedule_item_${index}_sub', '');
        await HomeWidget.saveWidgetData<String>('schedule_item_${index}_status', '');
        await HomeWidget.saveWidgetData<String>('schedule_item_${index}_type', '');
        await HomeWidget.saveWidgetData<bool>('schedule_item_${index}_is_done', false);
        await HomeWidget.saveWidgetData<String>('schedule_item_${index}_action_label', '');
        await HomeWidget.saveWidgetData<String>('schedule_item_${index}_action_uri', '');
      }
    }

    await HomeWidget.updateWidget(androidName: scheduleWidgetProvider);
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
