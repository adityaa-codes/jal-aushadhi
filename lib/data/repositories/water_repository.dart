import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../domain/models/water_log.dart';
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

  WaterRepository({LocalDbService? dbService}) : _dbService = dbService ?? LocalDbService.instance;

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

  Future<WaterLog> logWater(int amountMl, {String mealContext = 'interval', DateTime? timestamp}) async {
    final validAmount = amountMl > 0 ? amountMl : 0;
    final log = WaterLog(
      id: _uuid.v4(),
      amountMl: validAmount,
      timestamp: timestamp ?? DateTime.now(),
      mealContext: mealContext,
    );
    if (validAmount > 0) {
      await _dbService.insertWaterLog(log);
    }
    return log;
  }

  Future<void> deleteWaterLog(String id) async {
    await _dbService.deleteWaterLog(id);
  }

  /// returns 7-day intake points starting from 6 days ago up to today
  Future<List<DailyIntakePoint>> getPast7DaysIntake() async {
    final now = DateTime.now();
    final todayMidnight = DateTime(now.year, now.month, now.day);
    final weekStart = todayMidnight.subtract(const Duration(days: 6));
    final weekEnd = todayMidnight.add(const Duration(days: 1));

    final logs = await _dbService.getWaterLogsBetween(weekStart, weekEnd);

    final points = <DailyIntakePoint>[];
    for (int i = 6; i >= 0; i--) {
      final date = todayMidnight.subtract(Duration(days: i));
      final nextDay = date.add(const Duration(days: 1));
      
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
