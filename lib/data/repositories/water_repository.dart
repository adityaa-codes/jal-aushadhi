import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../domain/models/water_log.dart';
import '../../domain/utils/calendar_date.dart';
import '../services/local_db_service.dart';

class DailyIntakePoint {
  final String dayLabel; // 'mon', 'tue', etc.
  final DateTime date;
  final int totalMl;
  final bool isToday;

  const DailyIntakePoint({
    required this.dayLabel,
    required this.date,
    required this.totalMl,
    required this.isToday,
  });
}

class WaterRepository {
  final LocalDbService _dbService;
  final _uuid = const Uuid();

  WaterRepository({required LocalDbService dbService}) : _dbService = dbService;

  Future<List<WaterLog>> getTodayLogs() {
    return _dbService.getWaterLogsForDate(DateTime.now());
  }

  Future<List<WaterLog>> getAllLogs() {
    return _dbService.getAllWaterLogs();
  }

  Future<List<WaterLog>> getLogsForDate(DateTime date) {
    return _dbService.getWaterLogsForDate(date);
  }

  Future<List<WaterLog>> getLogsBetween(DateTime start, DateTime end) {
    return _dbService.getWaterLogsBetween(start, end);
  }

  Future<int> getTodayTotalMl() async {
    final logs = await getTodayLogs();
    return logs.fold<int>(0, (sum, log) => sum + log.amountMl);
  }

  /// Persists a positive hydration intake entry and returns `null` if [amountMl] is non-positive.
  Future<WaterLog?> logWater(
    int amountMl, {
    String mealContext = 'interval',
    DateTime? timestamp,
  }) async {
    if (amountMl <= 0) return null;
    final log = WaterLog(
      id: _uuid.v4(),
      amountMl: amountMl,
      timestamp: timestamp ?? DateTime.now(),
      mealContext: mealContext,
    );
    await _dbService.insertWaterLog(log);
    return log;
  }

  Future<void> deleteWaterLog(String id) async {
    await _dbService.deleteWaterLog(id);
  }

  /// returns 7-day intake points starting from 6 days ago up to today
  Future<List<DailyIntakePoint>> getPast7DaysIntake() async {
    final now = DateTime.now();
    final todayMidnight = CalendarDate.startOfDay(now);
    final weekStart = CalendarDate.addDays(todayMidnight, -6);
    final weekEnd = CalendarDate.addDays(todayMidnight, 1);

    final logs = await _dbService.getWaterLogsBetween(weekStart, weekEnd);

    final points = <DailyIntakePoint>[];
    for (int i = 6; i >= 0; i--) {
      final date = CalendarDate.addDays(todayMidnight, -i);
      final nextDay = CalendarDate.addDays(date, 1);
      
      final dayLogs = logs.where((l) => 
        (l.timestamp.isAfter(date) || l.timestamp.isAtSameMomentAs(date)) && 
        l.timestamp.isBefore(nextDay)
      );
      final total = dayLogs.fold<int>(0, (sum, l) => sum + l.amountMl);
      
      points.add(DailyIntakePoint(
        dayLabel: DateFormat('E').format(date).toLowerCase(),
        date: date,
        totalMl: total,
        isToday: i == 0,
      ));
    }

    return points;
  }
}
