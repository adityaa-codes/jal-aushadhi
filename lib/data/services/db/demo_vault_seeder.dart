import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../../../domain/models/dose_log.dart';
import '../../../domain/models/medicine.dart';
import '../../../domain/models/user_settings.dart';
import '../../../domain/models/water_log.dart';
import '../../../domain/utils/calendar_date.dart';

/// Seeds default settings and sample regimen rows for fresh or demo vaults.
class DemoVaultSeeder {
  const DemoVaultSeeder({Uuid uuid = const Uuid()}) : _uuid = uuid;

  final Uuid _uuid;

  /// Inserts initial default user settings and seeds demo regimen rows inside [db].
  Future<void> seedInitialData(
    DatabaseExecutor db, {
    bool hasCompletedOnboarding = false,
    DateTime? referenceTime,
  }) async {
    final now = referenceTime ?? DateTime.now();
    final initialSettings = UserSettings(hasCompletedOnboarding: hasCompletedOnboarding);
    final map = initialSettings.toMap()..['id'] = 1;
    await db.insert('user_settings', map);
    await seedDemoData(db, now);
  }

  /// Inserts sample medications, hydration logs, and today's initial dose log inside [db].
  Future<void> seedDemoData(
    DatabaseExecutor db, [
    DateTime? referenceTime,
  ]) async {
    final now = referenceTime ?? DateTime.now();
    final medicines = [
      Medicine(
        id: _uuid.v4(),
        name: 'metformin',
        dosage: '500',
        unit: 'mg',
        format: 'pill',
        scheduledTime: '08:30',
        foodTiming: 'after breakfast',
        frequency: 'daily',
        currentStock: 14,
        refillThreshold: 7,
        totalQuantity: 30,
        isCritical: true,
        createdAt: CalendarDate.shiftWallClockDays(now, -16),
      ),
      Medicine(
        id: _uuid.v4(),
        name: 'vitamin b-complex',
        dosage: '1',
        unit: 'capsule',
        format: 'capsule',
        scheduledTime: '08:00',
        foodTiming: 'before breakfast',
        frequency: 'weekdays',
        currentStock: 45,
        refillThreshold: 10,
        totalQuantity: 60,
        createdAt: CalendarDate.shiftWallClockDays(now, -15),
      ),
      Medicine(
        id: _uuid.v4(),
        name: 'vitamin d3',
        dosage: '1000',
        unit: 'iu',
        format: 'drops',
        scheduledTime: '13:00',
        foodTiming: 'with lunch',
        frequency: 'mon, wed, fri',
        currentStock: 28,
        refillThreshold: 5,
        totalQuantity: 30,
        createdAt: CalendarDate.shiftWallClockDays(now, -10),
      ),
      Medicine(
        id: _uuid.v4(),
        name: 'omega 3',
        dosage: '1000',
        unit: 'mg',
        format: 'capsule',
        scheduledTime: '20:30',
        foodTiming: 'after dinner',
        frequency: 'daily',
        currentStock: 7,
        refillThreshold: 7,
        totalQuantity: 30,
        createdAt: CalendarDate.shiftWallClockDays(now, -23),
      ),
    ];

    for (final med in medicines) {
      final map = med.toMap()..['isSeedDemo'] = 1;
      await db.insert('medicines', map);
    }

    final waterLogs = [
      WaterLog(
        id: _uuid.v4(),
        amountMl: 300,
        timestamp: DateTime(now.year, now.month, now.day, 8, 0),
        mealContext: 'before breakfast',
      ),
      WaterLog(
        id: _uuid.v4(),
        amountMl: 250,
        timestamp: DateTime(now.year, now.month, now.day, 10, 30),
        mealContext: 'morning interval',
      ),
      WaterLog(
        id: _uuid.v4(),
        amountMl: 400,
        timestamp: DateTime(now.year, now.month, now.day, 12, 30),
        mealContext: 'before lunch',
      ),
      WaterLog(
        id: _uuid.v4(),
        amountMl: 500,
        timestamp: DateTime(now.year, now.month, now.day, 14, 45),
        mealContext: 'afternoon hydrate',
      ),
    ];

    for (final wl in waterLogs) {
      await db.insert('water_logs', wl.toMap());
    }

    for (int i = 1; i <= 6; i++) {
      final pastDate = CalendarDate.addDays(now, -i);
      final seededAmount = 2100 + (i * 70 % 400);
      await db.insert(
        'water_logs',
        WaterLog(
          id: _uuid.v4(),
          amountMl: seededAmount,
          timestamp: DateTime(pastDate.year, pastDate.month, pastDate.day, 14, 0),
          mealContext: 'daily aggregated',
        ).toMap(),
      );
    }

    await db.insert(
      'dose_logs',
      DoseLog(
        id: _uuid.v4(),
        medicineId: medicines[0].id,
        medicineName: medicines[0].name,
        dosage: medicines[0].dosage,
        unit: medicines[0].unit,
        action: 'taken',
        timestamp: DateTime(now.year, now.month, now.day, 8, 31),
      ).toMap(),
    );
  }
}
