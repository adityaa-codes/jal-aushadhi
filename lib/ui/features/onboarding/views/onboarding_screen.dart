import 'dart:convert';
import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../../domain/models/clock_time.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../../../core/widgets/themed_time_picker.dart';
import '../../../core/widgets/vibration_scope.dart';
import '../view_models/onboarding_view_model.dart';

/// Calm 1-screen v2 welcome flow with pre-filled tappable meal and water defaults.
class OnboardingScreen extends StatefulWidget {
  final OnboardingViewModel? viewModel;
  final AppDependencies? dependencies;
  final VoidCallback? onComplete;
  final bool isReplay;

  const OnboardingScreen({
    super.key,
    this.viewModel,
    this.dependencies,
    this.onComplete,
    this.isReplay = false,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final AppDependencies _deps;
  late final OnboardingViewModel _viewModel;
  bool _isLocalVm = false;
  bool _isRestoring = false;

  @override
  void initState() {
    super.initState();
    _deps = widget.dependencies ?? AppDependencies.legacyBridge();
    if (widget.viewModel != null) {
      _viewModel = widget.viewModel!;
    } else {
      _viewModel = OnboardingViewModel(
        dependencies: _deps,
        isCleanSlate: true,
      );
      _isLocalVm = true;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _viewModel.checkSystemReadiness();
      }
    });
  }

  @override
  void dispose() {
    if (_isLocalVm) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  Future<void> _openMealsSheet(OnboardingViewModel vm) async {
    final colors = AppColors.of(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      builder: (sheetCtx) => ListenableBuilder(
        listenable: vm,
        builder: (_, _) {
          final s = vm.settings;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.textTertiary.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'meal times',
                    style: AppTypography.headlineSmall.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'water pauses gently around meals and anchors your doses',
                    style: AppTypography.bodySmall.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _MealPickerRow(
                    icon: Icons.wb_twilight_rounded,
                    label: 'breakfast',
                    time: s.breakfastTime,
                    onPick: (t) => vm.updateRoutineTimes(breakfast: t),
                  ),
                  const SizedBox(height: 8),
                  _MealPickerRow(
                    icon: Icons.wb_sunny_rounded,
                    label: 'lunch',
                    time: s.lunchTime,
                    onPick: (t) => vm.updateRoutineTimes(lunch: t),
                  ),
                  const SizedBox(height: 8),
                  _MealPickerRow(
                    icon: Icons.nights_stay_rounded,
                    label: 'dinner',
                    time: s.dinnerTime,
                    onPick: (t) => vm.updateRoutineTimes(dinner: t),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.slateBlue,
                        foregroundColor: colors.onPrimary,
                        elevation: 0,
                        minimumSize: const Size(48, 40),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      child: Text(
                        'done',
                        style: AppTypography.sans(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: colors.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openWaterGoalSheet(OnboardingViewModel vm) async {
    final colors = AppColors.of(context);
    const presets = [1500, 2000, 2500, 3000, 3500];
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surface,
      builder: (sheetCtx) => ListenableBuilder(
        listenable: vm,
        builder: (_, _) {
          final current = vm.settings.effectiveDailyTargetMl;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.textTertiary.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'daily water goal',
                    style: AppTypography.headlineSmall.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'pick a calm starting target; adjust anytime in water',
                    style: AppTypography.bodySmall.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: presets.map((ml) {
                      final selected = current == ml;
                      return FocusableSurface(
                        semanticLabel: '$ml ml',
                        semanticSelected: selected,
                        borderRadius: BorderRadius.circular(999),
                        decoration: BoxDecoration(
                          color: selected
                              ? colors.slateBlueMuted
                              : colors.surfaceElevated,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        onTap: () {
                          vm.playSelectionHaptic();
                          vm.updateCustomTarget(ml);
                        },
                        child: Text(
                          '${_formatThousands(ml)} ml',
                          style: AppTypography.mono(
                            fontSize: 12.5,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected
                                ? colors.slateBlue
                                : colors.textPrimary,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.slateBlue,
                        foregroundColor: colors.onPrimary,
                        elevation: 0,
                        minimumSize: const Size(48, 40),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      child: Text(
                        'done',
                        style: AppTypography.sans(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: colors.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _handleRestoreBackup() async {
    if (_isRestoring) return;
    setState(() => _isRestoring = true);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (files.isEmpty || !mounted) return;
      final bytes = await files.single.readAsBytes();
      final raw = utf8.decode(bytes);
      final result = await _deps.backupService.restoreVault(raw);
      if (!mounted) return;
      if (result.success) {
        final settings = await _deps.settingsRepo.getSettings();
        final completed = settings.copyWith(hasCompletedOnboarding: true);
        await _deps.settingsRepo.saveSettings(completed);
        if (!mounted) return;
        AppFeedback.show(
          context,
          message: 'backup restored',
          icon: Icons.check_circle_outline_rounded,
          accentColor: AppColors.of(context).sage,
        );
        widget.onComplete?.call();
      } else {
        AppFeedback.show(
          context,
          message: result.message.toLowerCase(),
          icon: Icons.error_outline_rounded,
          accentColor: AppColors.of(context).alertRed,
        );
      }
    } catch (e) {
      if (!mounted) return;
      AppFeedback.show(
        context,
        message: 'could not read backup file',
        icon: Icons.error_outline_rounded,
        accentColor: AppColors.of(context).alertRed,
      );
    } finally {
      if (mounted) {
        setState(() => _isRestoring = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return VibrationScope(
      vibrationService: _deps.vibrationService,
      child: ListenableBuilder(
        listenable: Listenable.merge([_viewModel, _deps.themeController]),
        builder: (context, _) {
          final vm = _viewModel;
          final colors = AppColors.of(context);
          final bHour = ClockTime.parse(vm.settings.breakfastTime).format24h().substring(0, 2);
          final lHour = ClockTime.parse(vm.settings.lunchTime).format24h().substring(0, 2);
          final dHour = ClockTime.parse(vm.settings.dinnerTime).format24h().substring(0, 2);
          final targetLabel = _formatThousands(vm.settings.effectiveDailyTargetMl);

          return Scaffold(
            backgroundColor: colors.background,
            body: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: math.max(0, constraints.maxHeight - 40),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (widget.isReplay)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: IconButton(
                                tooltip: 'close',
                                onPressed: () => Navigator.of(context).maybePop(),
                                icon: Icon(
                                  Icons.arrow_back_rounded,
                                  color: colors.textSecondary,
                                ),
                              ),
                            )
                          else
                            const SizedBox(height: 8),
                          TweenAnimationBuilder<double>(
                            tween: Tween<double>(begin: 0.0, end: 1.0),
                            duration: AppMotion.durationOf(
                              context,
                              AppMotion.entrance,
                            ),
                            curve: AppMotion.curve,
                            builder: (context, t, child) => Opacity(
                              opacity: 0.65 + (0.35 * t),
                              child: Transform.translate(
                                offset: Offset(0, (1.0 - t) * 10),
                                child: child,
                              ),
                            ),
                            child: Column(
                              children: [
                                _WelcomeHeroGraphic(colors: colors),
                                const SizedBox(height: 22),
                                Text(
                                  'jal aushadhi',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.headlineLarge.copyWith(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w700,
                                    color: colors.textPrimary,
                                    letterSpacing: -0.6,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'calm medicines & water around your meals',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.bodyMedium.copyWith(
                                    color: colors.textSecondary,
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.surface,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.lock_outline_rounded,
                                        size: 13,
                                        color: colors.sage,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          'stored on this phone · no account',
                                          textAlign: TextAlign.center,
                                          style: AppTypography.sans(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: colors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 22),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    _DefaultPill(
                                      icon: Icons.restaurant_rounded,
                                      accent: colors.alertAmber,
                                      text: 'meals $bHour · $lHour · $dHour',
                                      semanticLabel: 'edit default meal times',
                                      onTap: () => _openMealsSheet(vm),
                                    ),
                                    _DefaultPill(
                                      icon: Icons.water_drop_rounded,
                                      accent: colors.slateBlue,
                                      text: 'water $targetLabel ml',
                                      semanticLabel:
                                          'edit default daily water goal',
                                      onTap: () => _openWaterGoalSheet(vm),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 28),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: colors.slateBlue,
                                    foregroundColor: colors.onPrimary,
                                    elevation: 0,
                                    minimumSize: const Size(48, 44),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                      vertical: 11,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onPressed: vm.isLoading
                                      ? null
                                      : () async {
                                          vm.setCleanSlate(true);
                                          final navigator = Navigator.of(context);
                                          await vm.completeOnboarding(
                                            onComplete: widget.onComplete,
                                            isReplay: widget.isReplay,
                                          );
                                          if (!mounted) return;
                                          if (widget.isReplay && navigator.canPop()) {
                                            navigator.pop(true);
                                          }
                                        },
                                  child: vm.isLoading
                                      ? SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor: AlwaysStoppedAnimation<Color>(
                                              colors.onPrimary,
                                            ),
                                          ),
                                        )
                                      : Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Flexible(
                                              child: Text(
                                                widget.isReplay
                                                    ? 'save defaults'
                                                    : 'start tracking',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTypography.sans(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  color: colors.onPrimary,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Icon(
                                              Icons.arrow_forward_rounded,
                                              size: 16,
                                              color: colors.onPrimary,
                                            ),
                                          ],
                                        ),
                                ),
                                const SizedBox(height: 6),
                                Center(
                                  child: TextButton.icon(
                                    style: TextButton.styleFrom(
                                      minimumSize: const Size(48, 36),
                                      foregroundColor: colors.textSecondary,
                                    ),
                                    onPressed: _isRestoring ? null : _handleRestoreBackup,
                                    icon: Icon(
                                      Icons.restore_rounded,
                                      size: 15,
                                      color: colors.textSecondary,
                                    ),
                                    label: Text(
                                      _isRestoring ? 'restoring...' : 'restore backup',
                                      style: AppTypography.sans(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  static String _formatThousands(int value) {
    final s = value.toString();
    if (s.length <= 3) return s;
    return '${s.substring(0, s.length - 3)},${s.substring(s.length - 3)}';
  }
}

class _DefaultPill extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String text;
  final String semanticLabel;
  final VoidCallback onTap;

  const _DefaultPill({
    required this.icon,
    required this.accent,
    required this.text,
    required this.semanticLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return FocusableSurface(
      semanticLabel: semanticLabel,
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(999),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: accent),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.mono(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: colors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.edit_rounded,
            size: 12,
            color: colors.textTertiary,
          ),
        ],
      ),
    );
  }
}

class _MealPickerRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String time;
  final ValueChanged<String> onPick;

  const _MealPickerRow({
    required this.icon,
    required this.label,
    required this.time,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return FocusableSurface(
      semanticLabel: '$label time $time',
      borderRadius: BorderRadius.circular(12),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      onTap: () async {
        final parsed = ClockTime.parse(time);
        final picked = await showThemedTimeOfDayPicker(
          context,
          initialTime: TimeOfDay(hour: parsed.hour, minute: parsed.minute),
          helpText: '$label time',
        );
        if (picked != null) {
          onPick(ClockTime(picked.hour, picked.minute).format24h());
        }
      },
      child: Row(
        children: [
          Icon(icon, size: 18, color: colors.alertAmber),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodyMedium.copyWith(color: colors.textPrimary),
            ),
          ),
          Text(
            time,
            style: AppTypography.mono(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.slateBlue,
            ),
          ),
        ],
      ),
    );
  }
}

/// Custom-painted welcome centerpiece pairing a glass water vessel, sage capsule, and meal rhythm arc.
class _WelcomeHeroGraphic extends StatelessWidget {
  final AppColorTokens colors;

  const _WelcomeHeroGraphic({required this.colors});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 168,
      height: 152,
      child: CustomPaint(
        painter: _WelcomeHeroPainter(colors: colors),
      ),
    );
  }
}

class _WelcomeHeroPainter extends CustomPainter {
  final AppColorTokens colors;

  const _WelcomeHeroPainter({required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 + 6);

    // Subtle soft ambient halo.
    canvas.drawCircle(
      center,
      64,
      Paint()..color = colors.slateBlue.withValues(alpha: 0.08),
    );

    // Dotted meal rhythm arc around top.
    final arcRect = Rect.fromCircle(center: center, radius: 66);
    final arcPaint = Paint()
      ..color = colors.alertAmber.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arcRect, math.pi * 1.15, math.pi * 0.7, false, arcPaint);

    // Three gentle meal markers along the arc.
    for (final angle in const [math.pi * 1.18, math.pi * 1.5, math.pi * 1.82]) {
      final pt = Offset(
        center.dx + math.cos(angle) * 66,
        center.dy + math.sin(angle) * 66,
      );
      canvas.drawCircle(pt, 4, Paint()..color = colors.alertAmber);
    }

    // Mini glass vessel on left-center.
    final vesselPath = Path()
      ..moveTo(center.dx - 38, center.dy - 26)
      ..lineTo(center.dx + 12, center.dy - 26)
      ..lineTo(center.dx + 6, center.dy + 34)
      ..quadraticBezierTo(center.dx + 5, center.dy + 40, center.dx - 2, center.dy + 40)
      ..lineTo(center.dx - 24, center.dy + 40)
      ..quadraticBezierTo(center.dx - 31, center.dy + 40, center.dx - 32, center.dy + 34)
      ..close();
    canvas.drawPath(vesselPath, Paint()..color = colors.surface);
    canvas.save();
    canvas.clipPath(vesselPath);
    final wave = Path()
      ..moveTo(center.dx - 44, center.dy + 4)
      ..quadraticBezierTo(center.dx - 24, center.dy - 3, center.dx - 12, center.dy + 4)
      ..quadraticBezierTo(center.dx, center.dy + 11, center.dx + 16, center.dy + 2)
      ..lineTo(center.dx + 16, center.dy + 46)
      ..lineTo(center.dx - 44, center.dy + 46)
      ..close();
    canvas.drawPath(wave, Paint()..color = colors.slateBlue.withValues(alpha: 0.85));
    canvas.drawCircle(
      Offset(center.dx - 19, center.dy + 21),
      2.6,
      Paint()..color = Colors.white.withValues(alpha: 0.35),
    );
    canvas.drawCircle(
      Offset(center.dx - 6, center.dy + 14),
      1.9,
      Paint()..color = Colors.white.withValues(alpha: 0.3),
    );
    canvas.restore();
    canvas.drawPath(
      vesselPath,
      Paint()
        ..color = colors.slateBlue.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // Floating sage capsule on right.
    canvas.save();
    canvas.translate(center.dx + 28, center.dy + 16);
    canvas.rotate(-0.55);
    final capRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-18, -10, 36, 20),
      const Radius.circular(10),
    );
    canvas.drawRRect(capRect, Paint()..color = colors.surfaceElevated);
    canvas.save();
    canvas.clipRRect(capRect);
    canvas.drawRect(const Rect.fromLTWH(-18, -10, 18, 20), Paint()..color = colors.sage);
    canvas.restore();
    canvas.drawRRect(
      capRect,
      Paint()
        ..color = colors.sage.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WelcomeHeroPainter oldDelegate) =>
      oldDelegate.colors != colors;
}
