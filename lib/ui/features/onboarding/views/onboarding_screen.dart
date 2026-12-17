import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../../domain/models/medicine.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/tactile_pressable.dart';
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
  static const Uuid _uuid = Uuid();

  late final OnboardingViewModel _viewModel;
  bool _isLocalVm = false;

  bool _isCustomMedicineExpanded = false;
  final _customNameController = TextEditingController(text: 'Atorvastatin');
  final _customDosageController = TextEditingController(text: '20');
  String _customUnit = 'mg';
  String _customFormat = 'pill';
  String _customScheduledTime = '21:00';
  String _customFoodTiming = 'after food';
  int _customStock = 30;
  bool _customIsCritical = false;

  bool _isCustomTargetEnabled = false;

  @override
  void initState() {
    super.initState();
    if (widget.viewModel != null) {
      _viewModel = widget.viewModel!;
    } else {
      final deps = widget.dependencies;
      _viewModel = OnboardingViewModel(
        settingsRepo: deps?.settingsRepo,
        medicineRepo: deps?.medicineRepo,
        notificationService: deps?.notificationService,
        biometricService: deps?.biometricService,
      );
      _isLocalVm = true;
    }

    _isCustomTargetEnabled = _viewModel.settings.customTargetWaterMl != null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewModel.checkSystemReadiness();
    });
  }

  @override
  void dispose() {
    _customNameController.dispose();
    _customDosageController.dispose();
    if (_isLocalVm) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  void _stageCustomMedicine() {
    final name = _customNameController.text.trim();
    if (name.isEmpty) {
      _viewModel.setFirstMedicine(null);
      return;
    }

    final existingCustomId = _viewModel.firstMedicine?.id;
    final med = Medicine(
      id: (existingCustomId != null && _isCustomMedicineExpanded)
          ? existingCustomId
          : _uuid.v4(),
      name: name.toLowerCase(),
      dosage: _customDosageController.text.trim().isEmpty
          ? '1'
          : _customDosageController.text.trim(),
      unit: _customUnit,
      format: _customFormat,
      scheduledTime: _customScheduledTime,
      foodTiming: _customFoodTiming,
      frequency: 'daily',
      currentStock: _customStock,
      refillThreshold: 7,
      totalQuantity: _customStock,
      isActive: true,
      isCritical: _customIsCritical,
      createdAt: DateTime.now(),
    );
    _viewModel.setFirstMedicine(med);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_viewModel, ThemeController.instance]),
      builder: (context, _) {
        final vm = _viewModel;
        final colors = AppColors.of(context);

        return Scaffold(
          backgroundColor: colors.background,
          body: SafeArea(
            child: Column(
              children: [
                _buildTopProgressHeader(vm, colors),
                Expanded(
                  child: SingleChildScrollView(
                    key: ValueKey<int>(vm.currentStep),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: _buildCurrentStepView(vm),
                  ),
                ),
                _buildBottomActionBar(vm, colors),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTopProgressHeader(OnboardingViewModel vm, AppColorTokens colors) {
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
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
                        maxLines: 1,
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
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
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
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: List.generate(5, (index) {
              final isPassed = index < vm.currentStep;
              final isCurrent = index == vm.currentStep;
              final name = stepNames[index];

              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: index == 4 ? 0 : 4),
                  child: Semantics(
                    selected: isCurrent,
                    child: TactilePressable(
                      semanticLabel: 'Go to step ${index + 1}: $name',
                      onTap: () => vm.goToStep(index),
                    scaleFactor: 0.96,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      alignment: Alignment.centerLeft,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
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
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.mono(
                              fontSize: 9.5,
                              fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                              color: isCurrent
                                  ? colors.slateBlue
                                  : (isPassed ? colors.textPrimary : colors.textTertiary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  ),
                ),
              );
            }),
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
        return OnboardingStepMedicine(
          viewModel: vm,
          isCustomExpanded: _isCustomMedicineExpanded,
          customNameController: _customNameController,
          customDosageController: _customDosageController,
          customUnit: _customUnit,
          customFormat: _customFormat,
          customScheduledTime: _customScheduledTime,
          customFoodTiming: _customFoodTiming,
          customStock: _customStock,
          customIsCritical: _customIsCritical,
          onToggleCustomExpanded: () {
            setState(() {
              _isCustomMedicineExpanded = !_isCustomMedicineExpanded;
            });
            if (_isCustomMedicineExpanded) {
              _stageCustomMedicine();
            }
          },
          onSelectPreset: (med) {
            setState(() => _isCustomMedicineExpanded = false);
            vm.setFirstMedicine(med);
          },
          onClearStaged: () {
            vm.setFirstMedicine(null);
            setState(() => _isCustomMedicineExpanded = false);
          },
          onCustomChanged: _stageCustomMedicine,
          onUnitChanged: (u) {
            setState(() => _customUnit = u);
            _stageCustomMedicine();
          },
          onFormatChanged: (f) {
            setState(() => _customFormat = f);
            _stageCustomMedicine();
          },
          onFoodTimingChanged: (t) {
            setState(() => _customFoodTiming = t);
            _stageCustomMedicine();
          },
          onScheduledTimeChanged: (time) {
            setState(() => _customScheduledTime = time);
            _stageCustomMedicine();
          },
          onStockChanged: (stock) {
            setState(() => _customStock = stock);
            _stageCustomMedicine();
          },
          onCriticalChanged: (val) {
            setState(() => _customIsCritical = val);
            _stageCustomMedicine();
          },
        );
    }
  }

  Widget _buildBottomActionBar(OnboardingViewModel vm, AppColorTokens colors) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (vm.currentStep > 0) ...[
              Expanded(
                flex: 1,
                child: OutlinedButton(
                  onPressed: vm.isLoading ? null : vm.prevStep,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.textPrimary,
                    side: BorderSide(color: colors.border, width: 1.2),
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                  ),
                  child: Text(
                    '← back',
                    style: AppTypography.mono(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: vm.isLoading
                    ? null
                    : () async {
                        if (vm.isLastStep) {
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
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                ),
                child: vm.isLoading
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(colors.onPrimary),
                        ),
                      )
                    : Text(
                        vm.isLastStep
                            ? (widget.isReplay
                                ? 'save changes & return →'
                                : 'initialize vault & enter →')
                            : _getNextButtonLabel(vm.currentStep),
                        style: AppTypography.mono(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.onPrimary,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getNextButtonLabel(int currentStep) {
    switch (currentStep) {
      case 0:
        return 'next: hydration baseline →';
      case 1:
        return 'next: daily routine →';
      case 2:
        return 'next: system readiness →';
      case 3:
        return 'next: first medicine →';
      default:
        return 'continue →';
    }
  }
}
