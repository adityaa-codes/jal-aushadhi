import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/ui/core/theme/app_theme.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/settings/views/settings_screen.dart';
import 'package:jal_aushadhi/ui/features/settings/view_models/settings_view_model.dart';
import 'helpers/test_dependencies.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('SettingsScreen renders About, Licenses, Privacy Policy and Medical Disclaimer dialogs',
      (WidgetTester tester) async {
    final deps = createScopedTestDependencies();
    final vm = SettingsViewModel(dependencies: deps);
    addTearDown(() async {
      await disposeScopedTestDependencies(deps, tester: tester);
      vm.dispose();
    });

    await tester.runAsync(() async {
      await deps.dbService.database;
      await vm.loadSettings();
    });

    tester.view.physicalSize = const Size(1080, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.dark,
        home: Scaffold(
          body: SettingsScreen(viewModel: vm, dependencies: deps),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 2. Verify About & Safety section is visible and destructive demo loader is gone
    final aboutHeaderFinder = find.text('about & safety');
    expect(aboutHeaderFinder, findsOneWidget);
    expect(find.text('load sample data'), findsNothing);
    expect(find.text('setup guide'), findsOneWidget);

    // 3. Test Medical Disclaimer Dialog
    final disclaimerFinder = find.text('medical notice');
    expect(disclaimerFinder, findsOneWidget);
    await tester.tap(disclaimerFinder);
    await tester.pumpAndSettle();

    expect(find.text('medical disclaimer'), findsOneWidget);
    expect(find.textContaining('not medical advice'), findsOneWidget);
    expect(find.textContaining('1. consult your physician'), findsOneWidget);
    expect(find.text('i understand'), findsOneWidget);

    // Dismiss disclaimer
    await tester.tap(find.text('i understand'));
    await tester.pumpAndSettle();
    expect(find.text('medical disclaimer'), findsNothing);

    // 4. Test Offline & Partner Mode Privacy Policy Dialog
    final privacyFinder = find.text('privacy');
    expect(privacyFinder, findsOneWidget);
    await tester.tap(privacyFinder);
    await tester.pumpAndSettle();

    expect(find.text('privacy policy'), findsOneWidget);
    expect(find.textContaining('1. offline mode (default)'), findsOneWidget);
    expect(find.textContaining('2. opt-in partner / online mode'), findsOneWidget);
    expect(find.text('close'), findsOneWidget);

    // Dismiss privacy dialog
    await tester.tap(find.text('close'));
    await tester.pumpAndSettle();
    expect(find.text('privacy policy'), findsNothing);

    // 5. Test Developer Contact & Diagnostics Dialog
    final contactFinder = find.text('contact');
    expect(contactFinder, findsOneWidget);
    await tester.tap(contactFinder);
    await tester.pumpAndSettle();

    expect(find.text('contact & support'), findsOneWidget);
    expect(find.textContaining('adityaa.developer@gmail.com'), findsOneWidget);
    expect(find.text('copy diagnostic report'), findsOneWidget);

    // Track clipboard calls with automatic tearDown cleanup
    String? copiedClipboardText;
    installMockClipboard(tester, (text) => copiedClipboardText = text);

    await tester.tap(find.text('copy diagnostic report'));
    await tester.pump();
    await pumpUntilCondition(tester, () => copiedClipboardText != null);
    await tester.pumpAndSettle();

    expect(copiedClipboardText, isNotNull);
    expect(copiedClipboardText, contains('Jal-Aushadhi Diagnostics Report'));
    expect(copiedClipboardText, contains('App Version: 2.1.0 (build 6)'));
    expect(copiedClipboardText, contains('Environment: 100% Offline Local SQLite'));

    // Dismiss contact dialog
    await tester.tap(find.text('close'));
    await tester.pumpAndSettle();
    expect(find.text('contact & support'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
