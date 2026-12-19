import '../../../domain/models/water_log.dart';
import '../../../domain/utils/calendar_date.dart';
import 'database_connection_manager.dart';

/// Data access object for hydration log queries and persistence.
class WaterLogDao {
  const WaterLogDao(this._connectionManager);

  final DatabaseConnectionManager _connectionManager;

  /// Returns all hydration logs recorded on [date]'s local calendar day.
  Future<List<WaterLog>> getWaterLogsForDate(DateTime date) async {
    final db = await _connectionManager.database;
    final startMs = CalendarDate.startOfDay(date).millisecondsSinceEpoch;
    final nextDayMs = CalendarDate.addDays(date, 1).millisecondsSinceEpoch;
    final maps = await db.query(
      'water_logs',
      where: 'timestampMs >= ? AND timestampMs < ?',
      whereArgs: [startMs, nextDayMs],
      orderBy: 'timestampMs DESC',
    );
    return maps.map(WaterLog.fromMap).toList();
  }

  /// Returns all hydration logs with timestamps in `[start, end)`.
  Future<List<WaterLog>> getWaterLogsBetween(DateTime start, DateTime end) async {
    final db = await _connectionManager.database;
    final maps = await db.query(
      'water_logs',
      where: 'timestampMs >= ? AND timestampMs < ?',
      whereArgs: [start.millisecondsSinceEpoch, end.millisecondsSinceEpoch],
      orderBy: 'timestampMs ASC',
    );
    return maps.map(WaterLog.fromMap).toList();
  }

  /// Inserts a hydration log entry.
  Future<void> insertWaterLog(WaterLog log) async {
    final db = await _connectionManager.database;
    await db.insert('water_logs', log.toMap());
  }

  /// Deletes a hydration log entry by [id].
  Future<void> deleteWaterLog(String id) async {
    final db = await _connectionManager.database;
    await db.delete('water_logs', where: 'id = ?', whereArgs: [id]);
  }

  /// Returns every stored hydration log ordered newest first.
  Future<List<WaterLog>> getAllWaterLogs() async {
    final db = await _connectionManager.database;
    final maps = await db.query('water_logs', orderBy: 'timestampMs DESC');
    return maps.map(WaterLog.fromMap).toList();
  }
}
