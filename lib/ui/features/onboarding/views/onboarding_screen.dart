import 'dart:convert';
import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../../domain/models/medicine.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/icon_tile_badge.dart';
import '../../../core/widgets/vibration_scope.dart';
import '../../medicine/views/add_medicine_modal.dart';
import '../view_models/onboarding_view_model.dart';
import 'widgets/onboarding_steps.dart';

/// Guided 4-step v2 onboarding teaching users how to configure meals, water goal,
/// multiple real medicines, personal cup sizes, and reminders without seeding demo data.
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

  Future<void> _openAddMedicine({Medicine? existing}) async {
    await MedicineFormModal.show(
      context,
      initialMedicine: existing,
      userSettings: _viewModel.settings,
      onSave: (med) => _viewModel.addStagedMedicine(med),
      onSaveMany: (meds) => _viewModel.addStagedMedicines(meds),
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
    } catch (_) {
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

  Future<void> _finish() async {
    final vm = _viewModel;
    if (!widget.isReplay) {
      vm.setCleanSlate(true);
    }
    final navigator = Navigator.of(context);
    await vm.completeOnboarding(
      onComplete: widget.onComplete,
      isReplay: widget.isReplay,
    );
    if (!mounted) return;
    if (widget.isReplay && navigator.canPop()) {
      navigator.pop(true);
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
          final step = vm.currentStep;

          return Scaffold(
            backgroundColor: colors.background,
            body: SafeArea(
              child: Column(
                children: [
                  if (step == 0 && widget.isReplay)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                        child: IconButton(
                          tooltip: 'close',
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: Icon(
                            Icons.arrow_back_rounded,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    )
                  else if (step > 0)
                    _WizardHeader(
                      step: step,
                      totalSteps: OnboardingViewModel.totalSteps,
                      showSkip: step < OnboardingViewModel.lastStep,
                      onBack: vm.prevStep,
                      onSkip: vm.nextStep,
                    ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      child: switch (step) {
                        0 => _WelcomeStep(
                            colors: colors,
                            isReplay: widget.isReplay,
                          ),
                        1 => OnboardingRoutineStep(vm: vm),
                        2 => OnboardingMedicinesStep(
                            vm: vm,
                            isReplay: widget.isReplay,
                            onAddMedicine: () => _openAddMedicine(),
                            onEditMedicine: (med) =>
                                _openAddMedicine(existing: med),
                          ),
                        _ => OnboardingWaterAndAlertsStep(vm: vm),
                      },
                    ),
                  ),
                  _WizardFooter(
                    step: step,
                    isLastStep: vm.isLastStep,
                    isReplay: widget.isReplay,
                    isLoading: vm.isLoading,
                    isRestoring: _isRestoring,
                    onPrimary: vm.isLastStep ? _finish : vm.nextStep,
                    onRestore: (!widget.isReplay && step == 0)
                        ? _handleRestoreBackup
                        : null,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _WizardHeader extends StatelessWidget {
  final int step;
  final int totalSteps;
  final bool showSkip;
  final VoidCallback onBack;
  final VoidCallback onSkip;

  const _WizardHeader({
    required this.step,
    required this.totalSteps,
    required this.showSkip,
    required this.onBack,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 12, 6),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'back',
                onPressed: onBack,
                icon: Icon(
                  Icons.arrow_back_rounded,
                  color: colors.textSecondary,
                ),
              ),
              Expanded(
                child: Text(
                  'step ${step + 1} of $totalSteps',
                  textAlign: TextAlign.center,
                  style: AppTypography.mono(
                    fontSize: 12,
                    color: colors.textTertiary,
                  ),
                ),
              ),
              SizedBox(
                width: 64,
                child: showSkip
                    ? TextButton(
                        onPressed: onSkip,
                        child: Text(
                          'skip',
                          style: AppTypography.sans(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: colors.textSecondary,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: List.generate(totalSteps, (i) {
                final filled = i <= step;
                return Expanded(
                  child: Container(
                    height: 3,
                    margin: EdgeInsets.only(right: i < totalSteps - 1 ? 6 : 0),
                    decoration: BoxDecoration(
                      color: filled
                          ? colors.slateBlue
                          : colors.textPrimary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _WizardFooter extends StatelessWidget {
  final int step;
  final bool isLastStep;
  final bool isReplay;
  final bool isLoading;
  final bool isRestoring;
  final VoidCallback onPrimary;
  final VoidCallback? onRestore;

  const _WizardFooter({
    required this.step,
    required this.isLastStep,
    required this.isReplay,
    required this.isLoading,
    required this.isRestoring,
    required this.onPrimary,
    this.onRestore,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final label = isLastStep
        ? (isReplay ? 'save setup' : 'start tracking')
        : (step == 0 ? 'set up' : 'next');

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isLastStep ? colors.sage : colors.slateBlue,
              foregroundColor: colors.onPrimary,
            ),
            onPressed: isLoading ? null : onPrimary,
            child: isLoading
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(colors.onPrimary),
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          label,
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
                        isLastStep
                            ? Icons.check_rounded
                            : Icons.arrow_forward_rounded,
                        size: 16,
                        color: colors.onPrimary,
                      ),
                    ],
                  ),
          ),
          if (onRestore != null) ...[
            const SizedBox(height: 4),
            Center(
              child: TextButton.icon(
                onPressed: isRestoring ? null : onRestore,
                icon: Icon(
                  Icons.restore_rounded,
                  size: 15,
                  color: colors.textSecondary,
                ),
                label: Text(
                  isRestoring ? 'restoring...' : 'restore backup',
                  style: AppTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WelcomeStep extends StatelessWidget {
  final AppColorTokens colors;
  final bool isReplay;

  const _WelcomeStep({
    required this.colors,
    required this.isReplay,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 16),
        _WelcomeHeroGraphic(colors: colors),
        const SizedBox(height: 20),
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
          'medicines and water timed around meals',
          textAlign: TextAlign.center,
          style: AppTypography.bodyMedium.copyWith(
            color: colors.textSecondary,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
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
                  'stored on this phone',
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
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              _OverviewItem(
                icon: Icons.schedule_rounded,
                color: colors.alertAmber,
                title: '1. meals & water goal',
                subtitle: 'pick your real meal times and daily target',
              ),
              const SizedBox(height: 12),
              _OverviewItem(
                icon: Icons.medication_outlined,
                color: colors.sage,
                title: '2. add your medicines',
                subtitle: isReplay
                    ? 'add more medicines to your list'
                    : 'add the schedules you take',
              ),
              const SizedBox(height: 12),
              _OverviewItem(
                icon: Icons.water_drop_outlined,
                color: colors.slateBlue,
                title: '3. cups & reminders',
                subtitle: 'set mug, glass, bottle sizes and turn on alerts',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OverviewItem extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  const _OverviewItem({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Row(
      children: [
        IconTileBadge(icon: icon, color: color, size: 34, iconSize: 17),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTypography.bodyMedium.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
              Text(
                subtitle,
                style: AppTypography.sans(
                  fontSize: 12,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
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

    canvas.drawCircle(
      center,
      64,
      Paint()..color = colors.slateBlue.withValues(alpha: 0.08),
    );

    final arcRect = Rect.fromCircle(center: center, radius: 66);
    final arcPaint = Paint()
      ..color = colors.alertAmber.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arcRect, math.pi * 1.15, math.pi * 0.7, false, arcPaint);

    for (final angle in const [math.pi * 1.18, math.pi * 1.5, math.pi * 1.82]) {
      final pt = Offset(
        center.dx + math.cos(angle) * 66,
        center.dy + math.sin(angle) * 66,
      );
      canvas.drawCircle(pt, 4, Paint()..color = colors.alertAmber);
    }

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
