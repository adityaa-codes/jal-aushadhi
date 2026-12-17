import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/data/repositories/medicine_repository.dart';

void main() {
  test('verify toggleDose behavior (taken, snooze, skip, untoggle, stock adjustment)', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    LocalDbService.instance.resetForTest(customPath: inMemoryDatabasePath);

    final repo = MedicineRepository();
    final meds = await repo.getMedicines();
    expect(meds.isNotEmpty, isTrue);

    // Pick second medicine (e.g. vitamin b-complex) with initial stock 45
    final med = meds.firstWhere((m) => m.name.contains('vitamin b'));
    final initialStock = med.currentStock;

    // 1. Toggle 'taken' -> creates taken log, decrements stock by 1
    await repo.toggleDose(med, 'taken');
    var logs = await repo.getTodayDoseLogs();
    var medLog = logs.firstWhere((l) => l.medicineId == med.id);
    expect(medLog.action, equals('taken'));
    var updatedMeds = await repo.getMedicines();
    var updatedMed = updatedMeds.firstWhere((m) => m.id == med.id);
    expect(updatedMed.currentStock, equals(initialStock - 1));

    // 2. Toggle 'taken' again -> untoggles (reverts/clears), stock restored
    await repo.toggleDose(updatedMed, 'taken');
    logs = await repo.getTodayDoseLogs();
    expect(logs.any((l) => l.medicineId == med.id), isFalse);
    updatedMeds = await repo.getMedicines();
    updatedMed = updatedMeds.firstWhere((m) => m.id == med.id);
    expect(updatedMed.currentStock, equals(initialStock));

    // 3. Toggle 'snooze' -> creates snooze log, stock unaffected
    await repo.toggleDose(updatedMed, 'snooze');
    logs = await repo.getTodayDoseLogs();
    medLog = logs.firstWhere((l) => l.medicineId == med.id);
    expect(medLog.action, equals('snooze'));
    updatedMeds = await repo.getMedicines();
    updatedMed = updatedMeds.firstWhere((m) => m.id == med.id);
    expect(updatedMed.currentStock, equals(initialStock));

    // 4. Switch from 'snooze' to 'skip' -> updates action, stock unaffected
    await repo.toggleDose(updatedMed, 'skip');
    logs = await repo.getTodayDoseLogs();
    medLog = logs.firstWhere((l) => l.medicineId == med.id);
    expect(medLog.action, equals('skip'));
    updatedMeds = await repo.getMedicines();
    updatedMed = updatedMeds.firstWhere((m) => m.id == med.id);
    expect(updatedMed.currentStock, equals(initialStock));

    // 5. Switch from 'skip' to 'taken' -> updates action, decrements stock
    await repo.toggleDose(updatedMed, 'taken');
    logs = await repo.getTodayDoseLogs();
    medLog = logs.firstWhere((l) => l.medicineId == med.id);
    expect(medLog.action, equals('taken'));
    updatedMeds = await repo.getMedicines();
    updatedMed = updatedMeds.firstWhere((m) => m.id == med.id);
    expect(updatedMed.currentStock, equals(initialStock - 1));

    // 6. Switch from 'taken' to 'snooze' -> updates action, restores stock
    await repo.toggleDose(updatedMed, 'snooze');
    logs = await repo.getTodayDoseLogs();
    medLog = logs.firstWhere((l) => l.medicineId == med.id);
    expect(medLog.action, equals('snooze'));
    updatedMeds = await repo.getMedicines();
    updatedMed = updatedMeds.firstWhere((m) => m.id == med.id);
    expect(updatedMed.currentStock, equals(initialStock));
  });
}
