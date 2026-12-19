import 'package:sqflite/sqflite.dart';
import '../../../domain/models/medicine.dart';
import 'database_connection_manager.dart';

/// Data access object for medication persistence and cascade cleanup.
class MedicineDao {
  const MedicineDao(this._connectionManager);

  final DatabaseConnectionManager _connectionManager;

  /// Returns all stored medications sorted by scheduled wall-clock time.
  Future<List<Medicine>> getMedicines() async {
    final db = await _connectionManager.database;
    final maps = await db.query('medicines', orderBy: 'scheduledTime ASC');
    return maps.map(Medicine.fromMap).toList();
  }

  /// Inserts or replaces a medication row.
  Future<void> insertMedicine(Medicine medicine) async {
    final db = await _connectionManager.database;
    await db.insert(
      'medicines',
      medicine.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Updates an existing medication row by its primary identifier.
  Future<void> updateMedicine(Medicine medicine) async {
    final db = await _connectionManager.database;
    await db.update(
      'medicines',
      medicine.toMap(),
      where: 'id = ?',
      whereArgs: [medicine.id],
    );
  }

  /// Transactionally deletes a medication and its dependent dose logs so orphans cannot persist.
  Future<void> deleteMedicine(String id) async {
    final db = await _connectionManager.database;
    await db.transaction((txn) async {
      await txn.delete('dose_logs', where: 'medicineId = ?', whereArgs: [id]);
      await txn.delete('medicines', where: 'id = ?', whereArgs: [id]);
    });
  }
}
