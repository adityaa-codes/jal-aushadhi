import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jal_aushadhi/core/constants/app_metadata.dart';
import 'package:jal_aushadhi/data/services/db/database_connection_manager.dart';
import 'package:jal_aushadhi/domain/models/clock_time.dart';
import 'package:jal_aushadhi/domain/models/domain_bounds.dart';
import 'package:jal_aushadhi/domain/models/dose_log.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/domain/models/water_log.dart';
import 'package:jal_aushadhi/domain/utils/calendar_date.dart';
import 'package:jal_aushadhi/ui/features/shell/views/startup_guard_views.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 1 verification gate: metadata, domain bounds, ClockTime, and DST', () {
    test('AppMetadata matches pubspec.yaml version and build cleanly', () {
      final pubspecText = File('pubspec.yaml').readAsStringSync();
      final match = RegExp(r'^version:\s*([^\s#]+)', multiLine: true).firstMatch(pubspecText);
      expect(match, isNotNull);
      expect(
        match!.group(1),
        equals('${AppMetadata.version}+${AppMetadata.buildNumber}'),
      );
      expect(pubspecText.contains('google_fonts:'), isFalse);
    });

    test('ClockTime handles invalid strings, strict validation, and clamping', () {
      expect(ClockTime.tryParse('08:30'), equals(const ClockTime(8, 30)));
      expect(ClockTime.tryParse('25:75'), isNull);
      expect(ClockTime.tryParse('-1:15'), isNull);
      expect(ClockTime.tryParse('abc:def'), isNull);
      expect(ClockTime.tryParse(''), isNull);

      expect(ClockTime.parse('9:5').format24h(), equals('09:05'));
      expect(ClockTime.parse('25:75').format24h(), equals('23:59'));
      expect(ClockTime.parse('-4:-2').format24h(), equals('00:00'));
      expect(
        ClockTime.parse('not-a-time', fallback: const ClockTime(7, 15)).format24h(),
        equals('07:15'),
      );
    });

    test('CalendarDate performs calendar-day and month-boundary shifts cleanly', () {
      final springDstEve = DateTime(2026, 3, 7, 14, 30);
      final springNextDay = CalendarDate.shiftWallClockDays(springDstEve, 1);
      expect(springNextDay, equals(DateTime(2026, 3, 8, 14, 30)));

      final fallDstEve = DateTime(2026, 10, 31, 22, 15);
      final fallNextDay = CalendarDate.shiftWallClockDays(fallDstEve, 1);
      expect(fallNextDay, equals(DateTime(2026, 11, 1, 22, 15)));

      expect(CalendarDate.addDays(DateTime(2026, 2, 28), 1), equals(DateTime(2026, 3, 1)));
      expect(CalendarDate.addDays(DateTime(2024, 2, 28), 1), equals(DateTime(2024, 2, 29)));
    });

    test('Domain fromMap deserializers enforce strict schema and clamp bounds', () {
      expect(
        () => Medicine.fromMap({'name': 'med', 'dosage': '10', 'scheduledTime': '08:00'}),
        throwsFormatException,
      );
      final clampedMed = Medicine.fromMap({
        'id': 'm1',
        'name': 'Metformin',
        'dosage': '500',
        'scheduledTime': '26:90',
        'currentStock': -12,
        'refillThreshold': -5,
        'totalQuantity': -1,
      });
      expect(clampedMed.scheduledTime, equals('23:59'));
      expect(clampedMed.currentStock, equals(0));
      expect(clampedMed.refillThreshold, equals(0));
      expect(clampedMed.totalQuantity, equals(0));

      expect(
        () => DoseLog.fromMap({
          'id': 'd1',
          'medicineId': 'm1',
          'medicineName': 'Metformin',
          'dosage': '500',
          'unit': 'mg',
          'action': 'bogus_action',
          'timestamp': DateTime.now().toUtc().toIso8601String(),
        }),
        throwsFormatException,
      );

      final clampedWater = WaterLog.fromMap({
        'id': 'w1',
        'amountMl': -250,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
      });
      expect(clampedWater.amountMl, equals(DomainBounds.minWaterLogMl));

      final largeWater = WaterLog.fromMap({
        'id': 'w2',
        'amountMl': 99999,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
      });
      expect(largeWater.amountMl, equals(DomainBounds.maxWaterLogMl));

      final clampedSettings = UserSettings.fromMap({
        'bodyWeightKg': 5.0,
        'calorieTarget': 99999,
        'activityLevel': 'extreme_bogus',
        'themeMode': 'neon_bogus',
        'wakeTime': '99:99',
        'sleepTime': 'invalid',
        'pauseBeforeMealMinutes': -20,
        'pauseAfterMealMinutes': 999,
        'customTargetWaterMl': 100,
      });
      expect(clampedSettings.bodyWeightKg, equals(DomainBounds.minBodyWeightKg));
      expect(clampedSettings.calorieTarget, equals(DomainBounds.maxCalorieTarget));
      expect(clampedSettings.activityLevel, equals('moderate'));
      expect(clampedSettings.themeMode, equals('system'));
      expect(clampedSettings.wakeTime, equals('23:59'));
      expect(clampedSettings.sleepTime, equals('23:00'));
      expect(clampedSettings.pauseBeforeMealMinutes, equals(DomainBounds.minPauseMinutes));
      expect(clampedSettings.pauseAfterMealMinutes, equals(DomainBounds.maxPauseMinutes));
      expect(clampedSettings.customTargetWaterMl, equals(DomainBounds.minDailyTargetMl));
    });

    test('Desktop resolveDatabasePath prefers ApplicationSupport and migrates legacy DB',
        () async {
      final tempRoot = Directory.systemTemp.createTempSync('jal_path_migration_');
      final supportDir = Directory(p.join(tempRoot.path, 'support'))..createSync();
      final docsDir = Directory(p.join(tempRoot.path, 'documents'))..createSync();

      const channel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        if (call.method == 'getApplicationSupportDirectory') {
          return supportDir.path;
        }
        if (call.method == 'getApplicationDocumentsDirectory') {
          return docsDir.path;
        }
        return tempRoot.path;
      });

      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
        if (tempRoot.existsSync()) tempRoot.deleteSync(recursive: true);
      });

      final legacyFile = File(p.join(docsDir.path, DatabaseConnectionManager.databaseFileName));
      legacyFile.writeAsStringSync('legacy-sqlite-bytes');

      final resolved = await DatabaseConnectionManager.resolveDatabasePath();
      expect(
        resolved,
        equals(p.join(supportDir.path, DatabaseConnectionManager.databaseFileName)),
      );
      expect(File(resolved).existsSync(), isTrue);
      expect(File(resolved).readAsStringSync(), equals('legacy-sqlite-bytes'));
      expect(legacyFile.existsSync(), isFalse);
    });
  });

  group('Phase 1 startup guard widgets', () {
    testWidgets('WebUnsupportedApp renders clear local-runtime guidance', (tester) async {
      await tester.pumpWidget(const WebUnsupportedApp());
      await tester.pumpAndSettle();

      expect(find.text('local runtime required'), findsOneWidget);
      expect(find.textContaining('local sqlite storage'), findsOneWidget);
    });

    testWidgets('DatabaseRecoveryApp shows error and retries without onboarding wipe',
        (tester) async {
      var retryCount = 0;
      await tester.pumpWidget(
        DatabaseRecoveryApp(
          errorMessage: 'SqliteException(14): unable to open database file',
          onRetry: () async {
            retryCount++;
            return null;
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('vault database recovery needed'), findsOneWidget);
      expect(find.textContaining('no tables were cleared'), findsOneWidget);
      expect(find.textContaining('SqliteException(14)'), findsOneWidget);

      await tester.tap(find.text('retry opening vault'));
      await tester.pumpAndSettle();
      expect(retryCount, equals(1));
    });
  });
}
