import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/data/repositories/water_repository.dart';
import 'package:jal_aushadhi/data/repositories/settings_repository.dart';
import 'package:jal_aushadhi/ui/features/water/view_models/water_view_model.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    LocalDbService.instance.resetForTest(customPath: inMemoryDatabasePath);
  });

  test('water log lifecycle: log with exact time, retrieve, delete/undo, and total ml update', () async {
    final repo = WaterRepository();
    final initialLogs = await repo.getTodayLogs();
    final initialTotal = await repo.getTodayTotalMl();

    // 1. Log water with exact current time (late evening so it is most recent)
    final now = DateTime.now();
    final exactTime = DateTime(now.year, now.month, now.day, 23, 45, 0);
    final log = await repo.logWater(350, mealContext: 'night hydrate', timestamp: exactTime);

    expect(log.amountMl, equals(350));
    expect(log.timestamp, equals(exactTime));
    expect(log.mealContext, equals('night hydrate'));

    // 2. Verify total ml and retrieval
    final updatedLogs = await repo.getTodayLogs();
    final updatedTotal = await repo.getTodayTotalMl();

    expect(updatedLogs.length, equals(initialLogs.length + 1));
    expect(updatedTotal, equals(initialTotal + 350));
    // Most recent log should be first
    expect(updatedLogs.first.id, equals(log.id));
    expect(updatedLogs.first.amountMl, equals(350));
    expect(updatedLogs.first.timestamp, equals(exactTime));

    // 3. Delete / undo water log
    await repo.deleteWaterLog(log.id);
    final finalLogs = await repo.getTodayLogs();
    final finalTotal = await repo.getTodayTotalMl();

    expect(finalLogs.length, equals(initialLogs.length));
    expect(finalTotal, equals(initialTotal));
    expect(finalLogs.any((l) => l.id == log.id), isFalse);
  });

  test('WaterViewModel dynamic cadence slots calculate meal-aware pauses and closest active slot', () async {
    final waterRepo = WaterRepository();
    final settingsRepo = SettingsRepository();
    final vm = WaterViewModel(waterRepo: waterRepo, settingsRepo: settingsRepo);

    await vm.loadWaterData();

    final slots = vm.dynamicCadenceSlots;
    expect(slots.isNotEmpty, isTrue);

    // Verify digestion pause slots are created
    final bufferSlots = slots.where((s) => s.isBuffer).toList();
    expect(bufferSlots.length, greaterThanOrEqualTo(2));
    expect(bufferSlots.any((s) => s.bufferLabel != null && s.bufferLabel!.contains('pause')), isTrue);

    // Verify at least one slot is current or logged
    final hasCurrentOrLogged = slots.any((s) => s.isCurrent || s.isLogged);
    expect(hasCurrentOrLogged, isTrue);
  });
}
