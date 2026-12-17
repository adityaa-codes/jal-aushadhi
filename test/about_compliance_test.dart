import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/settings/views/settings_screen.dart';
import 'package:jal_aushadhi/ui/features/settings/view_models/settings_view_model.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    LocalDbService.instance.resetForTest(customPath: inMemoryDatabasePath);
  });

  testWidgets('SettingsScreen renders About, Licenses, Privacy Policy and Medical Disclaimer dialogs',
      (WidgetTester tester) async {
    final vm = SettingsViewModel();
    await tester.runAsync(() async {
      await LocalDbService.instance.database;
      await vm.loadSettings();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    tester.view.physicalSize = const Size(1080, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsScreen(viewModel: vm),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 2. Verify About & Compliance section is visible
    final aboutHeaderFinder = find.text('about & legal compliance');
    expect(aboutHeaderFinder, findsOneWidget);
    expect(find.text('v1.0.0 (build 1)'), findsOneWidget);
    expect(find.text('privacy-first · zero telemetry · open-source attribution'), findsOneWidget);

    // 3. Test Medical Disclaimer Dialog
    final disclaimerFinder = find.text('medical & regulatory disclaimer');
    expect(disclaimerFinder, findsOneWidget);
    await tester.tap(disclaimerFinder);
    await tester.pumpAndSettle();

    expect(find.text('medical disclaimer'), findsOneWidget);
    expect(find.textContaining('NOT MEDICAL ADVICE'), findsOneWidget);
    expect(find.textContaining('1. CONSULT YOUR PHYSICIAN'), findsOneWidget);
    expect(find.text('i understand'), findsOneWidget);

    // Dismiss disclaimer
    await tester.tap(find.text('i understand'));
    await tester.pumpAndSettle();
    expect(find.text('medical disclaimer'), findsNothing);

    // 4. Test 100% Offline Privacy Policy Dialog
    final privacyFinder = find.text('privacy policy (offline vault declaration)');
    expect(privacyFinder, findsOneWidget);
    await tester.tap(privacyFinder);
    await tester.pumpAndSettle();

    expect(find.text('offline privacy policy'), findsOneWidget);
    expect(find.textContaining('1. ZERO DATA COLLECTION'), findsOneWidget);
    expect(find.textContaining('2. 100% ON-DEVICE STORAGE'), findsOneWidget);
    expect(find.text('close'), findsOneWidget);

    // Dismiss privacy dialog
    await tester.tap(find.text('close'));
    await tester.pumpAndSettle();
    expect(find.text('offline privacy policy'), findsNothing);

    // 5. Test Developer Contact & Diagnostics Dialog
    final contactFinder = find.text('contact developer & bug report');
    expect(contactFinder, findsOneWidget);
    await tester.tap(contactFinder);
    await tester.pumpAndSettle();

    expect(find.text('contact & support'), findsOneWidget);
    expect(find.textContaining('adityaa.developer@gmail.com'), findsOneWidget);
    expect(find.text('copy diagnostic report'), findsOneWidget);

    // Track clipboard calls
    String? copiedClipboardText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall methodCall) async {
        if (methodCall.method == 'Clipboard.setData') {
          copiedClipboardText = (methodCall.arguments as Map)['text'] as String?;
          return null;
        }
        return null;
      },
    );

    await tester.tap(find.text('copy diagnostic report'));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();

    expect(copiedClipboardText, isNotNull);
    expect(copiedClipboardText, contains('Jal-Aushadhi Diagnostics Report'));
    expect(copiedClipboardText, contains('App Version: 1.0.0 (build 1)'));
    expect(copiedClipboardText, contains('Environment: 100% Offline Local SQLite'));

    // Dismiss contact dialog
    await tester.tap(find.text('close'));
    await tester.pumpAndSettle();
    expect(find.text('contact & support'), findsNothing);
  });
}
