import 'package:material_ui/material_ui.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../../../core/widgets/vibration_scope.dart';
import '../view_models/onboarding_view_model.dart';
import 'steps/step_hydration.dart';
import 'steps/step_medicine.dart';
import 'steps/step_privacy.dart';
import 'steps/step_routine.dart';
import 'steps/step_system.dart';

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
  bool _isCustomTargetEnabled = false;

  @override
  void initState() {
    super.initState();
    _deps = widget.dependencies ?? AppDependencies.legacyBridge();
    if (widget.viewModel != null) {
      _viewModel = widget.viewModel!;
    } else {
      _viewModel = OnboardingViewModel(dependencies: _deps);
      _isLocalVm = true;
    }

    _isCustomTargetEnabled = _viewModel.settings.customTargetWaterMl != null;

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

  @override
  Widget build(BuildContext context) {
    return VibrationScope(
      vibrationService: _deps.vibrationService,
      child: ListenableBuilder(
        listenable: Listenable.merge([_viewModel, _deps.themeController]),
        builder: (context, _) {
          final vm = _viewModel;
          final colors = AppColors.of(context);

          return Scaffold(
            backgroundColor: colors.background,
            body: SafeArea(
              child: Column(
                children: [
                  FocusTraversalGroup(
                    child: _buildTopProgressHeader(vm, colors),
                  ),
                  Expanded(
                    child: FocusTraversalGroup(
                      child: SingleChildScrollView(
                        key: ValueKey<int>(vm.currentStep),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: _buildCurrentStepView(vm),
                      ),
                    ),
                  ),
                  FocusTraversalGroup(
                    child: _buildBottomActionBar(vm, colors),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTopProgressHeader(
    OnboardingViewModel vm,
    AppColorTokens colors,
  ) {
    const stepNames = [
      '01 privacy',
      '02 hydration',
      '03 routine',
      '04 system',
      '05 medicine',
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.border, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(1.0);
              final isCompactHeader =
                  constraints.maxWidth < 340 || textScale > 1.35;
              final brandRow = Row(
                mainAxisSize:
                    isCompactHeader ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: colors.sage,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.isReplay
                          ? 'clinical vault · replay'
                          : 'jal aushadhi · clinical vault',
                      maxLines: isCompactHeader ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.mono(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ],
              );
              final stepBadge = Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 2.5,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: colors.border),
                ),
                child: Text(
                  'step ${vm.currentStep + 1} of 5',
                  style: AppTypography.mono(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colors.slateBlue,
                  ),
                ),
              );
              if (isCompactHeader) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    brandRow,
                    const SizedBox(height: 6),
                    stepBadge,
                  ],
                );
              }
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: brandRow),
                  const SizedBox(width: 8),
                  stepBadge,
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(1.0);
              final wrapTabs = constraints.maxWidth < 340 || textScale > 1.35;

              Widget buildStepTab(int index, {required bool isWrapped}) {
                final isPassed = index < vm.currentStep;
                final isCurrent = index == vm.currentStep;
                final name = stepNames[index];
                final statePrefix = isCurrent
                    ? 'Current step'
                    : (isPassed ? 'Completed step' : 'Upcoming step');

                return FocusableSurface(
                  semanticLabel: '$statePrefix ${index + 1} of 5: $name',
                  semanticSelected: isCurrent,
                  shrinkWrap: isWrapped,
                  minHeight: 48,
                  padding: isWrapped
                      ? const EdgeInsets.symmetric(horizontal: 6, vertical: 6)
                      : const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
                  alignment: Alignment.centerLeft,
                  onTap: () => vm.goToStep(index),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: isWrapped ? 72 : null,
                        height: 4,
                        decoration: BoxDecoration(
                          color: isCurrent
                              ? colors.slateBlue
                              : (isPassed ? colors.sage : colors.border),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        name,
                        maxLines: isWrapped ? 1 : (textScale > 1.25 ? 2 : 1),
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.mono(
                          fontSize: 9.5,
                          fontWeight: isCurrent
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isCurrent
                              ? colors.slateBlue
                              : (isPassed
                                  ? colors.textPrimary
                                  : colors.textTertiary),
                        ),
                      ),
                    ],
                  ),
                );
              }

              if (wrapTabs) {
                return Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: List.generate(
                    5,
                    (index) => buildStepTab(index, isWrapped: true),
                  ),
                );
              }

              return Row(
                children: List.generate(5, (index) {
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: index == 4 ? 0 : 4),
                      child: buildStepTab(index, isWrapped: false),
                    ),
                  );
                }),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentStepView(OnboardingViewModel vm) {
    switch (vm.currentStep) {
      case 0:
        return const OnboardingStepPrivacy();
      case 1:
        return OnboardingStepHydration(
          viewModel: vm,
          isCustomTargetEnabled: _isCustomTargetEnabled,
          onCustomTargetToggled: (val) {
            setState(() => _isCustomTargetEnabled = val);
            if (!val) {
              vm.updateCustomTarget(null);
            } else {
              vm.updateCustomTarget(vm.settings.computedDailyTargetMl);
            }
          },
        );
      case 2:
        return OnboardingStepRoutine(viewModel: vm);
      case 3:
        return OnboardingStepSystem(viewModel: vm);
      case 4:
      default:
        return OnboardingStepMedicine(viewModel: vm);
    }
  }

  Widget _buildBottomActionBar(
    OnboardingViewModel vm,
    AppColorTokens colors,
  ) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final backButton = OutlinedButton(
      onPressed: vm.isLoading ? null : vm.prevStep,
      style: outlinedFocusStyle(
        colors: colors,
        restBorderColor: colors.border,
        restBorderWidth: 1.2,
        foregroundColor: colors.textPrimary,
      ),
      child: Text(
        '← back',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: AppTypography.mono(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: colors.textPrimary,
        ),
      ),
    );

    final nextButton = ElevatedButton(
      onPressed: vm.isLoading
          ? null
          : () async {
              if (vm.isLastStep) {
                if (!vm.validateForCompletion()) {
                  AppFeedback.showToast(
                    context,
                    'please check custom medicine inputs',
                  );
                  return;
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
              } else {
                vm.nextStep();
              }
            },
      style: ElevatedButton.styleFrom(
        backgroundColor: colors.slateBlue,
        foregroundColor: colors.onPrimary,
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
        ),
      ),
      child: vm.isLoading
          ? SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                semanticsLabel: 'Saving configuration',
                valueColor: AlwaysStoppedAnimation<Color>(
                  colors.onPrimary,
                ),
              ),
            )
          : Text(
              vm.isLastStep
                  ? (widget.isReplay
                      ? 'save changes & return →'
                      : 'initialize vault & enter →')
                  : _getNextButtonLabel(vm.currentStep),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppTypography.mono(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.onPrimary,
              ),
            ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final shouldStack = textScale > 1.45 || constraints.maxWidth < 340;
            if (shouldStack) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  nextButton,
                  if (vm.currentStep > 0) ...[
                    const SizedBox(height: 8),
                    backButton,
                  ],
                ],
              );
            }
            return Row(
              children: [
                if (vm.currentStep > 0) ...[
                  Expanded(flex: 1, child: backButton),
                  const SizedBox(width: 10),
                ],
                Expanded(flex: 2, child: nextButton),
              ],
            );
          },
        ),
      ),
    );
  }

  String _getNextButtonLabel(int currentStep) {
    return switch (currentStep) {
      0 => 'next: hydration baseline →',
      1 => 'next: daily routine →',
      2 => 'next: system readiness →',
      3 => 'next: first medicine →',
      _ => 'continue →',
    };
  }
}
