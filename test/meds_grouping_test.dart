import 'package:flutter_test/flutter_test.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/ui/core/theme/app_theme.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/medicine/view_models/medicine_view_model.dart';
import 'package:jal_aushadhi/ui/features/medicine/views/medicine_locker_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'helpers/test_dependencies.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('MedicineLockerScreen groups duplicate schedules and splits sections',
      (tester) async {
    final deps = createScopedTestDependencies();
    final vm = MedicineViewModel(dependencies: deps);
    addTearDown(() async {
      await disposeScopedTestDependencies(deps, tester: tester);
      vm.dispose();
    });

    await tester.runAsync(() async {
      final db = await deps.dbService.database;
      await db.delete('medicines');
      await db.delete('dose_logs');
      final now = DateTime(2026, 12, 26, 8, 0);
      await deps.medicineRepo.addMedicine(
        Medicine(
          id: 'd1',
          name: 'dolo 650',
          dosage: '500',
          unit: 'mg',
          scheduledTime: '07:30',
          foodTiming: 'before food',
          frequency: 'daily',
          currentStock: 30,
          createdAt: now,
        ),
      );
      await deps.medicineRepo.addMedicine(
        Medicine(
          id: 'd2',
          name: 'dolo 650',
          dosage: '500',
          unit: 'mg',
          scheduledTime: '22:30',
          foodTiming: 'anytime',
          frequency: 'daily',
          currentStock: 30,
          createdAt: now,
        ),
      );
      await deps.medicineRepo.addMedicine(
        Medicine(
          id: 'p1',
          name: 'ibuprofen',
          dosage: '1',
          unit: 'dose',
          scheduledTime: '09:00',
          frequency: 'as needed',
          currentStock: 12,
          createdAt: now,
        ),
      );
      await deps.medicineRepo.addMedicine(
        Medicine(
          id: 'x1',
          name: 'zinc',
          dosage: '1',
          unit: 'dose',
          scheduledTime: '13:00',
          frequency: 'daily',
          isActive: false,
          currentStock: 15,
          createdAt: now,
        ),
      );
      await vm.loadMedicines();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: MedicineLockerScreen(viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();

    // Header summarizes unique active meds vs scheduled rows.
    expect(find.text('2 meds · 2 scheduled'), findsOneWidget);
    expect(find.text('scheduled'), findsOneWidget);
    expect(find.text('as needed'), findsOneWidget);
    expect(find.text('paused'), findsOneWidget);

    // dolo 650 renders ONCE as a grouped card with both time rows inside.
    expect(find.text('dolo 650'), findsOneWidget);
    expect(find.text('500 mg · every day · 2 times'), findsOneWidget);
    expect(find.text('07:30'), findsOneWidget);
    expect(find.text('22:30'), findsOneWidget);

    // Optional dose ('1 dose') is omitted for ibuprofen and zinc.
    expect(find.textContaining('1 dose'), findsNothing);
    expect(find.text('ibuprofen'), findsOneWidget);
    expect(find.text('zinc'), findsOneWidget);
  });
}
