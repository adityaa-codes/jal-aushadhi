import 'package:flutter_test/flutter_test.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/domain/utils/meal_anchor.dart';
import 'package:jal_aushadhi/ui/core/theme/app_theme.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/medicine/views/add_medicine_modal.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
  });

  test('MealAnchor defines grouped before/after meal options and preserves legacy with_lunch', () {
    expect(
      MealAnchor.values.map((a) => a.label).toList(),
      [
        'before breakfast',
        'after breakfast',
        'before lunch',
        'after lunch',
        'before dinner',
        'after dinner',
      ],
    );
    expect(MealAnchor.fromId('with_lunch'), MealAnchor.afterLunch);
    expect(MealAnchor.fromId('bedtime'), isNull);
  });

  testWidgets('MedicineFormModal groups meal schedules and supports multi-selecting across meals',
      (tester) async {
    final saved = <Medicine>[];
    const settings = UserSettings();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: MedicineFormModal(
            userSettings: settings,
            onSave: (_) async {},
            onSaveMany: (meds) async => saved.addAll(meds),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('breakfast'), findsOneWidget);
    expect(find.text('lunch'), findsOneWidget);
    expect(find.text('dinner'), findsOneWidget);
    expect(find.text('custom'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'dolo 650');
    await tester.pump();

    expect(find.text('save medicine'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('before breakfast'));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    expect(find.text('save 2 schedules'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('after lunch'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('before dinner'));
    await tester.pumpAndSettle();
    expect(find.text('4 selected'), findsOneWidget);
    expect(find.text('save 4 schedules'), findsOneWidget);

    await tester.tap(find.text('save 4 schedules'));
    await tester.pumpAndSettle();

    expect(saved.length, 4);
    expect(saved.map((m) => m.mealAnchor).toList(), [
      'before_breakfast',
      'after_breakfast',
      'after_lunch',
      'before_dinner',
    ]);
    expect(saved.every((m) => m.name == 'dolo 650'), isTrue);
  });

  testWidgets('MedicineFormModal stays single-select when editing an existing medicine',
      (tester) async {
    Medicine? updated;
    final existing = Medicine(
      id: 'm1',
      name: 'vitamin d',
      dosage: '1000',
      unit: 'iu',
      format: 'pill',
      scheduledTime: '08:30',
      mealAnchor: 'after_breakfast',
      createdAt: DateTime(2026, 1, 1),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: MedicineFormModal(
            initialMedicine: existing,
            onSave: (med) async => updated = med,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('after dinner'));
    await tester.pumpAndSettle();

    expect(find.text('2 selected'), findsNothing);
    expect(find.text('save changes'), findsOneWidget);

    await tester.tap(find.text('save changes'));
    await tester.pumpAndSettle();

    expect(updated, isNotNull);
    expect(updated!.mealAnchor, 'after_dinner');
  });

  testWidgets('MedicineFormModal allows leaving dose blank and hides explicit dose',
      (tester) async {
    Medicine? saved;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: MedicineFormModal(
            onSave: (med) async => saved = med,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('mg'), findsNothing);

    await tester.enterText(find.byType(TextField).first, 'multivitamin');
    await tester.tap(find.text('save medicine'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.dosage, '1');
    expect(saved!.unit, 'dose');
    expect(saved!.hasExplicitDose, isFalse);
    expect(saved!.displayDose, isEmpty);
  });

  testWidgets('MedicineFormModal replaces twice with days row and only when needed toggle',
      (tester) async {
    final saved = <Medicine>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: MedicineFormModal(
            onSave: (med) async => saved.add(med),
            onSaveMany: (meds) async => saved.addAll(meds),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'pain relief');
    await tester.tap(find.bySemanticsLabel('after dinner'));
    await tester.pumpAndSettle();
    expect(find.text('save 2 schedules'), findsOneWidget);

    await tester.tap(find.text('more options'));
    await tester.pumpAndSettle();

    expect(find.text('twice'), findsNothing);
    expect(find.text('every day'), findsOneWidget);
    expect(find.text('weekdays'), findsOneWidget);
    expect(find.text('weekends'), findsOneWidget);
    expect(find.text('pick days'), findsOneWidget);

    final toggle = find.bySemanticsLabel('only when needed toggle');
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(find.text('as needed · no reminder'), findsOneWidget);
    expect(find.text('save medicine'), findsOneWidget);

    await tester.ensureVisible(find.text('save medicine'));
    await tester.tap(find.text('save medicine'));
    await tester.pumpAndSettle();

    expect(saved.length, 1);
    expect(saved.first.frequency, 'as needed');
    expect(saved.first.mealAnchor, isNull);
  });
}
