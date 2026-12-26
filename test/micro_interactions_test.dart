import 'package:flutter_test/flutter_test.dart';
import 'package:jal_aushadhi/data/services/vibration_service.dart';
import 'package:jal_aushadhi/ui/core/theme/app_motion.dart';
import 'package:jal_aushadhi/ui/core/theme/app_theme.dart';
import 'package:jal_aushadhi/ui/core/widgets/app_feedback.dart';
import 'package:jal_aushadhi/ui/core/widgets/compact_switch.dart';
import 'package:jal_aushadhi/ui/core/widgets/focusable_surface.dart';
import 'package:jal_aushadhi/ui/core/widgets/progress_ring.dart';
import 'package:jal_aushadhi/ui/core/widgets/vibration_scope.dart';
import 'package:jal_aushadhi/ui/core/widgets/water_vessel_gauge.dart';
import 'package:material_ui/material_ui.dart';

class _SpyVibrationService extends VibrationService {
  final List<String> calls = [];

  @override
  Future<void> tap() async => calls.add('tap');

  @override
  Future<void> selection() async => calls.add('selection');

  @override
  Future<void> success() async => calls.add('success');

  @override
  Future<void> alert() async => calls.add('alert');
}

Widget _wrap({
  required Widget child,
  required VibrationService vib,
  bool disableAnimations = false,
}) {
  return MaterialApp(
    theme: AppTheme.darkTheme,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: VibrationScope(
        vibrationService: vib,
        child: Scaffold(body: Center(child: child)),
      ),
    ),
  );
}

void main() {
  testWidgets('AppMotion returns Duration.zero when reduced motion is enabled', (tester) async {
    Duration? normal;
    Duration? reduced;

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: false),
          child: Builder(
            builder: (ctx) {
              normal = AppMotion.durationOf(ctx, AppMotion.medium);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (ctx) {
              reduced = AppMotion.durationOf(ctx, AppMotion.medium);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(normal, AppMotion.medium);
    expect(reduced, Duration.zero);
  });

  testWidgets('FocusableSurface emits configured haptic on tap and selection on long press', (tester) async {
    final vib = _SpyVibrationService();
    var tapped = 0;
    var longPressed = 0;

    await tester.pumpWidget(
      _wrap(
        vib: vib,
        child: FocusableSurface(
          semanticLabel: 'vessel cup',
          haptic: SurfaceHaptic.tap,
          onTap: () => tapped++,
          onLongPress: () => longPressed++,
          child: const Text('250'),
        ),
      ),
    );

    await tester.tap(find.text('250'));
    await tester.pumpAndSettle();
    expect(tapped, 1);
    expect(vib.calls, ['tap']);

    await tester.longPress(find.text('250'));
    await tester.pumpAndSettle();
    expect(longPressed, 1);
    expect(vib.calls, ['tap', 'selection']);
  });

  testWidgets('CompactSwitch emits selection haptic on change', (tester) async {
    final vib = _SpyVibrationService();
    bool value = false;

    await tester.pumpWidget(
      _wrap(
        vib: vib,
        child: StatefulBuilder(
          builder: (_, setState) => CompactSwitch(
            semanticLabel: 'sample toggle',
            value: value,
            onChanged: (next) => setState(() => value = next),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(value, isTrue);
    expect(vib.calls, ['selection']);
  });

  testWidgets('AppFeedback differentiates success, selection, and none haptics', (tester) async {
    final vib = _SpyVibrationService();
    late BuildContext capturedCtx;

    await tester.pumpWidget(
      _wrap(
        vib: vib,
        child: Builder(
          builder: (ctx) {
            capturedCtx = ctx;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    AppFeedback.show(capturedCtx, message: 'took dose', haptic: FeedbackHaptic.success);
    await tester.pump();
    AppFeedback.show(capturedCtx, message: 'skipped dose', haptic: FeedbackHaptic.selection);
    await tester.pump();
    AppFeedback.show(capturedCtx, message: 'silent notice', haptic: FeedbackHaptic.none);
    await tester.pump();

    expect(vib.calls, ['success', 'selection']);
  });

  testWidgets('WaterVesselGauge and ProgressRing settle cleanly without looping animations', (tester) async {
    final vib = _SpyVibrationService();
    double progress = 0.2;

    await tester.pumpWidget(
      _wrap(
        vib: vib,
        child: StatefulBuilder(
          builder: (_, setState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              WaterVesselGauge(
                progress: progress,
                width: 110,
                height: 126,
                showTicks: true,
                centerLabel: '${(progress * 100).round()}%',
              ),
              const SizedBox(height: 12),
              ProgressRing(
                progress: progress,
                size: 52,
                child: Text(
                  '${(progress * 100).round()}%',
                  key: ValueKey<int>((progress * 100).round()),
                ),
              ),
              TextButton(
                onPressed: () => setState(() => progress = 0.65),
                child: const Text('fill'),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    await tester.tap(find.text('fill'));
    await tester.pump(const Duration(milliseconds: 180));
    await tester.pumpAndSettle();

    expect(find.text('65%'), findsNWidgets(2));
  });

  testWidgets('WaterVesselGauge renders immediately when disableAnimations is true', (tester) async {
    final vib = _SpyVibrationService();
    await tester.pumpWidget(
      _wrap(
        vib: vib,
        disableAnimations: true,
        child: const WaterVesselGauge.mini(
          progress: 0.8,
          centerLabel: '80%',
        ),
      ),
    );

    await tester.pump();
    expect(find.text('80%'), findsOneWidget);
  });
}
