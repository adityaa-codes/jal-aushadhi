import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/data/services/partner/partner_http_transport.dart';
import 'package:jal_aushadhi/domain/models/partner/partner_link.dart';
import 'package:jal_aushadhi/domain/models/partner/partner_scopes.dart';
import 'package:jal_aushadhi/domain/models/partner/sync_state.dart';
import 'package:jal_aushadhi/ui/core/theme/app_theme.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/partner/view_models/partner_context_controller.dart';
import 'package:jal_aushadhi/ui/features/partner/view_models/partner_view_model.dart';
import 'package:jal_aushadhi/ui/features/partner/views/partner_auth_screen.dart';
import 'package:jal_aushadhi/ui/features/partner/views/partner_hub_screen.dart';
import 'package:jal_aushadhi/ui/features/partner/views/widgets/partner_context_banner.dart';
import 'helpers/test_dependencies.dart';

class _StubTransport implements PartnerHttpTransport {
  @override
  Future<PartnerHttpResponse> send({
    required String method,
    required Uri uri,
    Map<String, String> headers = const {},
    String? body,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    if (uri.path == '/v1/auth/register') {
      return const PartnerHttpResponse(
        statusCode: 201,
        body:
            '{"accessToken":"a","refreshToken":"r","expiresInSeconds":900,"deviceId":"d-1","isNewUser":true,"recoveryCode":"ABCD-EFGH-JKLM-NPQR","user":{"id":"u-1","email":"mom@example.com","displayName":"Mom","timezoneId":"UTC"}}',
      );
    }
    if (uri.path == '/v1/auth/login') {
      return const PartnerHttpResponse(
        statusCode: 200,
        body:
            '{"accessToken":"a","refreshToken":"r","expiresInSeconds":900,"deviceId":"d-1","isNewUser":false,"user":{"id":"u-1","email":"mom@example.com","displayName":"Mom","timezoneId":"UTC"}}',
      );
    }
    return const PartnerHttpResponse(statusCode: 200, body: '{}');
  }
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('PartnerContextController resets active partner after 15 minutes backgrounded', () {
    var now = DateTime.utc(2026, 12, 21, 10, 0);
    final controller = PartnerContextController(clock: () => now);
    const link = PartnerLink(
      id: 'l-1',
      ownerUserId: 'o-1',
      partnerUserId: 'p-1',
      direction: 'incoming_partner',
      peerDisplayName: 'Mom',
      peerTimezoneId: 'Asia/Kolkata',
      status: 'active',
      scopes: PartnerScopes(canManageMeds: true),
      updatedAtMs: 0,
    );

    controller.selectPartner(link);
    expect(controller.isViewingPartner, isTrue);

    controller.handleLifecycleState(AppLifecycleState.paused);
    now = now.add(const Duration(minutes: 10));
    controller.handleLifecycleState(AppLifecycleState.resumed);
    expect(controller.isViewingPartner, isTrue);

    controller.handleLifecycleState(AppLifecycleState.paused);
    now = now.add(const Duration(minutes: 16));
    controller.handleLifecycleState(AppLifecycleState.resumed);
    expect(controller.isViewingPartner, isFalse);
  });

  testWidgets('PartnerContextBanner shows managing guardrail and PartnerAuthScreen handles 320x640 @ 2.0x',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PartnerContextController();
    const momLink = PartnerLink(
      id: 'l-mom',
      ownerUserId: 'o-mom',
      partnerUserId: 'p-me',
      direction: 'incoming_partner',
      peerDisplayName: 'Mom',
      peerTimezoneId: 'Asia/Kolkata',
      status: 'active',
      scopes: PartnerScopes(canManageMeds: true, canLogOnBehalf: true),
      updatedAtMs: 0,
    );

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 640),
          textScaler: TextScaler.linear(2.0),
        ),
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: PartnerContextBanner(
              controller: controller,
              activeIncomingLinks: const [momLink],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('me'), findsOneWidget);
    expect(find.text('mom'), findsOneWidget);
    await tester.tap(find.text('mom'));
    await tester.pumpAndSettle();
    expect(find.textContaining("managing mom's regimen"), findsOneWidget);
    expect(tester.takeException(), isNull);

    final deps = createScopedTestDependencies(
      partnerHttpTransport: _StubTransport(),
    );
    final vm = PartnerViewModel(dependencies: deps);
    addTearDown(() async {
      await disposeScopedTestDependencies(deps, tester: tester);
      vm.dispose();
    });

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 640),
          textScaler: TextScaler.linear(2.0),
        ),
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: PartnerAuthScreen(viewModel: vm),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('requires internet'), findsOneWidget);
    expect(find.textContaining('cloudflare d1'), findsOneWidget);
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('sign in'), 200, scrollable: scrollable);
    expect(find.text('sign in'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('create account'), 200, scrollable: scrollable);
    expect(find.text('create account'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('reset'), 200, scrollable: scrollable);
    expect(find.text('reset'), findsOneWidget);
    await tester.ensureVisible(find.text('create account'));
    await tester.pumpAndSettle();
    await tester.drag(scrollable, const Offset(0, -120));
    await tester.pumpAndSettle();
    await tester.tap(find.text('create account'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('display name'), 200, scrollable: scrollable);
    expect(find.text('display name'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('reset'), -200, scrollable: scrollable);
    await tester.ensureVisible(find.text('reset'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('reset'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('16-character recovery code'),
      200,
      scrollable: scrollable,
    );
    expect(find.text('16-character recovery code'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PartnerHubScreen renders offline default and online linked state cleanly',
      (WidgetTester tester) async {
    final deps = createScopedTestDependencies(
      partnerHttpTransport: _StubTransport(),
    );
    final vm = PartnerViewModel(dependencies: deps);
    addTearDown(() async {
      await disposeScopedTestDependencies(deps, tester: tester);
      vm.dispose();
    });

    await tester.runAsync(() async {
      await deps.dbService.database;
      await vm.loadLocalState();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: PartnerHubScreen(viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('offline by default'), findsOneWidget);

    await tester.runAsync(() async {
      await deps.dbService.syncDao.saveSyncState(
        const SyncState(mode: 'online', userId: 'u-1', email: 'mom@example.com', deviceId: 'd-1'),
      );
      await deps.dbService.partnerDao.upsertLinks([
        const PartnerLink(
          id: 'l-1',
          ownerUserId: 'u-1',
          partnerUserId: 'u-2',
          direction: 'outgoing_owner',
          peerDisplayName: 'Rahul',
          peerTimezoneId: 'Asia/Kolkata',
          status: 'active',
          updatedAtMs: 100,
        ),
      ]);
      await vm.loadLocalState();
    });
    await tester.pumpAndSettle();
    expect(find.text('mom@example.com'), findsOneWidget);
    expect(find.text('linked partners'), findsOneWidget);
    expect(find.text('1/3'), findsOneWidget);
    expect(find.textContaining('rahul'), findsOneWidget);
  });
}
