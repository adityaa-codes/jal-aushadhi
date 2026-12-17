import 'package:flutter/material.dart';
import '../../../../domain/models/medicine.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/compact_chip.dart';
import '../../../core/widgets/compact_switch.dart';
import '../../../core/widgets/stepper_control.dart';
import '../../../core/widgets/tactile_pressable.dart';
import '../view_models/onboarding_view_model.dart';

class OnboardingScreen extends StatefulWidget {
  final OnboardingViewModel? viewModel;
  final VoidCallback? onComplete;
  final bool isReplay;

  const OnboardingScreen({
    super.key,
    this.viewModel,
    this.onComplete,
    this.isReplay = false,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final OnboardingViewModel _viewModel;
  bool _isLocalVm = false;

  // Custom medicine form state
  bool _isCustomMedicineExpanded = false;
  final _customNameController = TextEditingController(text: 'Atorvastatin');
  final _customDosageController = TextEditingController(text: '20');
  String _customUnit = 'mg';
  String _customFormat = 'pill';
  String _customScheduledTime = '21:00';
  String _customFoodTiming = 'after food';
  int _customStock = 30;
  bool _customIsCritical = false;

  // Custom water target state
  bool _isCustomTargetEnabled = false;

  @override
  void initState() {
    super.initState();
    if (widget.viewModel != null) {
      _viewModel = widget.viewModel!;
    } else {
      _viewModel = OnboardingViewModel();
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

  Future<void> _pickTime({
    required String currentTime,
    required ValueChanged<String> onSelected,
  }) async {
    final parts = currentTime.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 8,
      minute: parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
    );

    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (context, child) {
        final isDark = ThemeController.instance.isDarkMode;
        return Theme(
          data: isDark
              ? ThemeData.dark().copyWith(
                  colorScheme: ColorScheme.dark(
                    primary: AppColors.slateBlue,
                    surface: AppColors.surface,
                    onSurface: AppColors.textPrimary,
                  ),
                )
              : ThemeData.light().copyWith(
                  colorScheme: ColorScheme.light(
                    primary: AppColors.slateBlue,
                    surface: AppColors.surface,
                    onSurface: AppColors.textPrimary,
                  ),
                ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      final formatted =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      onSelected(formatted);
    }
  }

  Medicine _buildVitaminD3Preset() {
    return Medicine(
      id: 'starter_vitamin_d3',
      name: 'vitamin d3',
      dosage: '1000',
      unit: 'IU',
      format: 'capsule',
      scheduledTime: _viewModel.settings.breakfastTime,
      foodTiming: 'with meal',
      frequency: 'daily',
      currentStock: 60,
      refillThreshold: 14,
      totalQuantity: 60,
      isActive: true,
      isCritical: false,
      instructions: 'take with breakfast meal for optimal lipid absorption',
      createdAt: DateTime.now(),
    );
  }

  Medicine _buildMetforminPreset() {
    return Medicine(
      id: 'starter_metformin',
      name: 'metformin',
      dosage: '500',
      unit: 'mg',
      format: 'pill',
      scheduledTime: '08:30',
      foodTiming: 'after food',
      frequency: 'daily',
      currentStock: 60,
      refillThreshold: 14,
      totalQuantity: 60,
      isActive: true,
      isCritical: true,
      instructions: 'take post-meal with full glass of water',
      createdAt: DateTime.now(),
    );
  }

  Medicine _buildThyroxinePreset() {
    return Medicine(
      id: 'starter_thyroxine',
      name: 'thyroxine',
      dosage: '50',
      unit: 'mcg',
      format: 'pill',
      scheduledTime: '07:30',
      foodTiming: 'before food',
      frequency: 'daily',
      currentStock: 30,
      refillThreshold: 7,
      totalQuantity: 30,
      isActive: true,
      isCritical: true,
      instructions: 'strict fasting: take on empty stomach 30m before breakfast',
      createdAt: DateTime.now(),
    );
  }

  void _stageCustomMedicine() {
    final name = _customNameController.text.trim();
    if (name.isEmpty) return;

    final med = Medicine(
      id: 'starter_custom_${DateTime.now().millisecondsSinceEpoch}',
      name: name.toLowerCase(),
      dosage: _customDosageController.text.trim().isEmpty ? '1' : _customDosageController.text.trim(),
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

        return Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: Column(
              children: [
                _buildTopProgressHeader(vm),
                Expanded(
                  child: SingleChildScrollView(
                    key: ValueKey<int>(vm.currentStep),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: _buildCurrentStepView(vm),
                  ),
                ),
                _buildBottomActionBar(vm),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- Top Navigation & Segmented Progress Bar ---
  Widget _buildTopProgressHeader(OnboardingViewModel vm) {
    final stepNames = [
      '01 privacy',
      '02 hydration',
      '03 routine',
      '04 system',
      '05 medicine',
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: AppColors.sage,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    widget.isReplay ? 'clinical vault · replay' : 'jal aushadhi · clinical vault',
                    style: AppTypography.mono(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  'step ${vm.currentStep + 1} of 5',
                  style: AppTypography.mono(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.slateBlue,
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
                  child: TactilePressable(
                    onTap: () => vm.goToStep(index),
                    scaleFactor: 0.96,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: isCurrent
                                ? AppColors.slateBlue
                                : (isPassed ? AppColors.sage : AppColors.border),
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
                                ? AppColors.slateBlue
                                : (isPassed ? AppColors.textPrimary : AppColors.textTertiary),
                          ),
                        ),
                      ],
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

  // --- Router for Current Step Content ---
  Widget _buildCurrentStepView(OnboardingViewModel vm) {
    switch (vm.currentStep) {
      case 0:
        return _buildStep1Privacy(vm);
      case 1:
        return _buildStep2Hydration(vm);
      case 2:
        return _buildStep3Routine(vm);
      case 3:
        return _buildStep4System(vm);
      case 4:
      default:
        return _buildStep5Medicine(vm);
    }
  }

  // =========================================================================
  // STEP 0: Welcome & Privacy Pledge
  // =========================================================================
  Widget _buildStep1Privacy(OnboardingViewModel vm) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.slateBlueMuted.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: AppColors.slateBlue.withValues(alpha: 0.4)),
          ),
          child: Text(
            'zero cloud telemetry · local sandbox',
            style: AppTypography.mono(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.slateBlue,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'jal aushadhi · clinical vault',
          style: AppTypography.headlineMedium.copyWith(letterSpacing: -0.5),
        ),
        const SizedBox(height: 6),
        Text(
          'sovereign personal health architecture designed for precision hydration cadence and meal-correlated prescription timing.',
          style: AppTypography.bodySmall.copyWith(height: 1.45),
        ),
        const SizedBox(height: 18),

        // 3 Pillars
        _buildPillarCard(
          icon: Icons.lock_outline,
          accentColor: AppColors.slateBlue,
          title: '100% on-device sqlite encryption',
          badgeText: 'offline sandbox',
          description:
              'all medical records, pill stocks, timestamps, and fluid logs are stored strictly inside your local device database. Zero remote telemetry and zero third-party cloud synchronization.',
        ),
        const SizedBox(height: 12),
        _buildPillarCard(
          icon: Icons.shield_outlined,
          accentColor: AppColors.sage,
          title: 'zero telemetry & analytics',
          badgeText: 'privacy pledge',
          description:
              'no tracking sdks, no advertising identifiers, no crash telemetry reporting, and no behavioral surveillance. Complete patient data autonomy.',
        ),
        const SizedBox(height: 12),
        _buildPillarCard(
          icon: Icons.sync_alt,
          accentColor: AppColors.alertAmber,
          title: 'dual health rhythm',
          badgeText: 'circadian homeostasis',
          description:
              'intelligent coordination between hydration intervals and meal-timed medication regimens that safeguards gastric digestive enzymes and avoids pill dysphagia.',
        ),
        const SizedBox(height: 18),

        // Clinical assurance box
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.verified_outlined, size: 18, color: AppColors.sage),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'this wizard will calibrate your metabolic fluid baseline, circadian schedule, and optional starter medications.',
                  style: AppTypography.mono(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildPillarCard({
    required IconData icon,
    required Color accentColor,
    required String title,
    required String badgeText,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: accentColor.withValues(alpha: 0.3)),
                ),
                child: Icon(icon, size: 16, color: accentColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.toLowerCase(),
                      style: AppTypography.mono(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      badgeText.toLowerCase(),
                      style: AppTypography.mono(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: accentColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            description,
            style: AppTypography.sans(
              fontSize: 12.5,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // STEP 1: Biometric Hydration Baseline
  // =========================================================================
  Widget _buildStep2Hydration(OnboardingViewModel vm) {
    final weight = vm.settings.bodyWeightKg;
    final calories = vm.settings.calorieTarget;
    final activity = vm.settings.activityLevel;

    // Equation values
    final baseFromWeight = (weight * 35).round();
    final metabolicCalories = ((calories / 100) * 15).round();
    int activityBonus = 0;
    if (activity == 'moderate') activityBonus = 200;
    if (activity == 'intense') activityBonus = 450;
    final totalMetabolic = metabolicCalories + activityBonus;
    final computedTarget = vm.settings.computedDailyTargetMl;
    final effectiveTarget = vm.settings.effectiveDailyTargetMl;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        Text('biometric hydration baseline', style: AppTypography.headlineMedium),
        const SizedBox(height: 4),
        Text(
          'calibrates real-time fluid intake target using body mass turnover and metabolic caloric expenditure.',
          style: AppTypography.bodySmall,
        ),
        const SizedBox(height: 16),

        // Live Formula Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.slateBlue, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.calculate_outlined, size: 16, color: AppColors.slateBlue),
                      const SizedBox(width: 6),
                      Text(
                        'dynamic formula target',
                        style: AppTypography.mono(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.slateBlue,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.slateBlue.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '${effectiveTarget}ml/day',
                      style: AppTypography.mono(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.slateBlue,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  '${weight.toStringAsFixed(1)}kg × 35ml + ${totalMetabolic}ml = ${computedTarget}ml/day',
                  style: AppTypography.mono(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'base: ${baseFromWeight}ml (35ml/kg) · metabolic: ${metabolicCalories}ml (15ml/100kcal) · activity bonus: +${activityBonus}ml',
                style: AppTypography.mono(
                  fontSize: 10.5,
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Body Weight Stepper
        _buildMetricRow(
          label: 'body weight (kg)',
          helper: 'baseline cellular turnover: 35ml/kg',
          child: StepperControl(
            valueText: '${weight.toStringAsFixed(1)} kg',
            accentColor: AppColors.slateBlue,
            onDecrement: () => vm.updateWeight((weight - 1.0).clamp(30.0, 200.0)),
            onIncrement: () => vm.updateWeight((weight + 1.0).clamp(30.0, 200.0)),
          ),
        ),
        const SizedBox(height: 14),

        // Activity Level Chips
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('physical activity profile', style: AppTypography.labelMono),
            const SizedBox(height: 3),
            Text(
              'thermoregulatory sweating and respiration compensations',
              style: AppTypography.bodySmall.copyWith(fontSize: 12),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: CompactChip(
                    label: 'sedentary',
                    isSelected: activity == 'sedentary',
                    selectedColor: AppColors.slateBlue,
                    onTap: () => vm.updateActivity('sedentary'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: CompactChip(
                    label: 'moderate (+200ml)',
                    isSelected: activity == 'moderate',
                    selectedColor: AppColors.slateBlue,
                    onTap: () => vm.updateActivity('moderate'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: CompactChip(
                    label: 'intense (+450ml)',
                    isSelected: activity == 'intense',
                    selectedColor: AppColors.slateBlue,
                    onTap: () => vm.updateActivity('intense'),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Daily Calorie Intake Stepper
        _buildMetricRow(
          label: 'daily calorie burn (kcal)',
          helper: 'metabolic water generation: 15ml per 100kcal',
          child: StepperControl(
            valueText: '$calories kcal',
            accentColor: AppColors.slateBlue,
            onDecrement: () => vm.updateCalorie((calories - 50).clamp(1000, 5000)),
            onIncrement: () => vm.updateCalorie((calories + 50).clamp(1000, 5000)),
          ),
        ),
        const SizedBox(height: 16),

        // Custom Target Override Option
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('custom target override', style: AppTypography.labelMono),
                        Text(
                          'override clinical formula with clinician prescribed volume',
                          style: AppTypography.bodySmall.copyWith(fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  CompactSwitch(
                    value: _isCustomTargetEnabled,
                    activeThumbColor: AppColors.slateBlue,
                    onChanged: (val) {
                      setState(() => _isCustomTargetEnabled = val);
                      if (val) {
                        vm.updateCustomTarget(computedTarget);
                      } else {
                        vm.updateCustomTarget(null);
                      }
                    },
                  ),
                ],
              ),
              if (_isCustomTargetEnabled) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'manual target:',
                      style: AppTypography.mono(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    StepperControl(
                      valueText: '${vm.settings.customTargetWaterMl ?? computedTarget} ml',
                      accentColor: AppColors.slateBlue,
                      onDecrement: () {
                        final cur = vm.settings.customTargetWaterMl ?? computedTarget;
                        vm.updateCustomTarget((cur - 50).clamp(1000, 6000));
                      },
                      onIncrement: () {
                        final cur = vm.settings.customTargetWaterMl ?? computedTarget;
                        vm.updateCustomTarget((cur + 50).clamp(1000, 6000));
                      },
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildMetricRow({
    required String label,
    required String helper,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTypography.labelMono),
                const SizedBox(height: 2),
                Text(helper, style: AppTypography.bodySmall.copyWith(fontSize: 11.5)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          child,
        ],
      ),
    );
  }

  // =========================================================================
  // STEP 2: Daily Routine & Meal Rhythm
  // =========================================================================
  Widget _buildStep3Routine(OnboardingViewModel vm) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        Text('daily routine & meal rhythm', style: AppTypography.headlineMedium),
        const SizedBox(height: 4),
        Text(
          'sets circadian baseline anchors and digestive pauses to prevent enzyme dilution during digestion.',
          style: AppTypography.bodySmall,
        ),
        const SizedBox(height: 16),

        // Sleep & Wake Row
        Text('circadian sleep-wake cycle', style: AppTypography.labelMono),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildTimePickerCard(
                title: 'wake-up',
                time: vm.settings.wakeTime,
                icon: Icons.wb_sunny_outlined,
                accentColor: AppColors.alertAmber,
                onTap: () => _pickTime(
                  currentTime: vm.settings.wakeTime,
                  onSelected: (time) => vm.updateRoutineTimes(wake: time),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildTimePickerCard(
                title: 'sleep time',
                time: vm.settings.sleepTime,
                icon: Icons.bedtime_outlined,
                accentColor: AppColors.slateBlue,
                onTap: () => _pickTime(
                  currentTime: vm.settings.sleepTime,
                  onSelected: (time) => vm.updateRoutineTimes(sleep: time),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Meal Schedule
        Text('meal schedule', style: AppTypography.labelMono),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildTimePickerCard(
                title: 'breakfast',
                time: vm.settings.breakfastTime,
                icon: Icons.free_breakfast_outlined,
                accentColor: AppColors.sage,
                onTap: () => _pickTime(
                  currentTime: vm.settings.breakfastTime,
                  onSelected: (time) => vm.updateRoutineTimes(breakfast: time),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildTimePickerCard(
                title: 'lunch',
                time: vm.settings.lunchTime,
                icon: Icons.restaurant_outlined,
                accentColor: AppColors.slateBlue,
                onTap: () => _pickTime(
                  currentTime: vm.settings.lunchTime,
                  onSelected: (time) => vm.updateRoutineTimes(lunch: time),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildTimePickerCard(
                title: 'dinner',
                time: vm.settings.dinnerTime,
                icon: Icons.dinner_dining_outlined,
                accentColor: AppColors.alertAmber,
                onTap: () => _pickTime(
                  currentTime: vm.settings.dinnerTime,
                  onSelected: (time) => vm.updateRoutineTimes(dinner: time),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Digestion Pause Buffers
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('digestion pause buffers', style: AppTypography.labelMono),
              const SizedBox(height: 4),
              Text(
                'silences fluid alerts to prevent gastric juice dilution',
                style: AppTypography.bodySmall.copyWith(fontSize: 12),
              ),
              const SizedBox(height: 12),

              // Pre-meal pause
              Text('pre-meal fluid pause:', style: AppTypography.mono(fontSize: 11.5, color: AppColors.textSecondary)),
              const SizedBox(height: 6),
              Row(
                children: [0, 15, 30, 45].map((mins) {
                  final isSelected = vm.settings.pauseBeforeMealMinutes == mins;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: CompactChip(
                      label: '${mins}m',
                      isSelected: isSelected,
                      selectedColor: AppColors.sage,
                      onTap: () => vm.updateMealPause(pre: mins),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),

              // Post-meal pause
              Text('post-meal fluid pause:', style: AppTypography.mono(fontSize: 11.5, color: AppColors.textSecondary)),
              const SizedBox(height: 6),
              Row(
                children: [0, 15, 30, 45, 60].map((mins) {
                  final isSelected = vm.settings.pauseAfterMealMinutes == mins;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: CompactChip(
                      label: '${mins}m',
                      isSelected: isSelected,
                      selectedColor: AppColors.sage,
                      onTap: () => vm.updateMealPause(post: mins),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Clinical Rationale Callout Card
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.biotech_outlined, size: 20, color: AppColors.sage),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'clinical rationale · gastric enzyme dilution',
                      style: AppTypography.mono(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.sage,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'drinking significant fluid volumes immediately before or after meals dilutes hydrochloric acid (HCl) and pepsin enzymes in gastric juice, impairing digestive kinetics. Jal-Aushadhi silences water reminders during these digestion buffer windows.',
                      style: AppTypography.sans(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildTimePickerCard({
    required String title,
    required String time,
    required IconData icon,
    required Color accentColor,
    required VoidCallback onTap,
  }) {
    return TactilePressable(
      onTap: onTap,
      scaleFactor: 0.96,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 14, color: accentColor),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    title.toLowerCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.mono(fontSize: 11, color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              time,
              style: AppTypography.mono(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // STEP 3: System Readiness & Permissions
  // =========================================================================
  Widget _buildStep4System(OnboardingViewModel vm) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        Text('system readiness & permissions', style: AppTypography.headlineMedium),
        const SizedBox(height: 4),
        Text(
          'verifies alarm execution pipelines, biometric authentication, and initial vault provisioning mode.',
          style: AppTypography.bodySmall,
        ),
        const SizedBox(height: 16),

        // Notification Permission Request
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: vm.isNotificationGranted ? AppColors.sage : AppColors.alertAmber,
              width: 1.2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        vm.isNotificationGranted ? Icons.check_circle_outline : Icons.notifications_active_outlined,
                        size: 18,
                        color: vm.isNotificationGranted ? AppColors.sage : AppColors.alertAmber,
                      ),
                      const SizedBox(width: 8),
                      Text('scheduled alarm notifications', style: AppTypography.labelMono),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: (vm.isNotificationGranted ? AppColors.sage : AppColors.alertAmber)
                          .withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      vm.isNotificationGranted ? 'active' : 'pending',
                      style: AppTypography.mono(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: vm.isNotificationGranted ? AppColors.sage : AppColors.alertAmber,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'required for delivering deterministic time-sensitive medication reminders and hourly hydration cadence notifications.',
                style: AppTypography.sans(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: vm.isNotificationGranted
                      ? null
                      : () => vm.requestNotificationPermission(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.slateBlue,
                    foregroundColor: AppColors.onPrimary,
                    disabledBackgroundColor: AppColors.surfaceElevated,
                    disabledForegroundColor: AppColors.textTertiary,
                    minimumSize: const Size(double.infinity, 48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                  ),
                  icon: Icon(
                    vm.isNotificationGranted ? Icons.done : Icons.lock_open,
                    size: 16,
                    color: vm.isNotificationGranted ? AppColors.textTertiary : AppColors.onPrimary,
                  ),
                  label: Text(
                    vm.isNotificationGranted ? 'permission verified' : 'grant alarm permission',
                    style: AppTypography.mono(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: vm.isNotificationGranted ? AppColors.textTertiary : AppColors.onPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Exact Alarm Permission explanation (Android 14)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.alarm_on_outlined, size: 18, color: AppColors.slateBlue),
                      const SizedBox(width: 8),
                      Text('exact alarms (android 14+)', style: AppTypography.labelMono),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.sage.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'ready',
                      style: AppTypography.mono(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.sage,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Android 14 strictly guards exact alarm scheduling via AlarmManager. Jal-Aushadhi uses foreground alarms with audio attributes to bypass OEM battery-optimization and ensure zero missed doses during deep device Doze mode.',
                style: AppTypography.sans(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Optional Biometric Vault Lock Toggle
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.slateBlue.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(Icons.fingerprint, size: 20, color: AppColors.slateBlue),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('biometric vault lock', style: AppTypography.labelMono),
                    const SizedBox(height: 2),
                    Text(
                      'require biometric scan / pin before opening prescription records',
                      style: AppTypography.bodySmall.copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              CompactSwitch(
                value: vm.settings.biometricLockEnabled,
                activeThumbColor: AppColors.slateBlue,
                onChanged: (val) => vm.updateBiometricLock(val),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Vault Mode Selection
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('vault initialization mode', style: AppTypography.labelMono),
              const SizedBox(height: 4),
              Text(
                'select starting database state for your medical locker',
                style: AppTypography.bodySmall.copyWith(fontSize: 12),
              ),
              const SizedBox(height: 12),

              // Clean Vault option
              TactilePressable(
                onTap: () => vm.setCleanSlate(true),
                scaleFactor: 0.98,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: vm.isCleanSlate
                        ? AppColors.slateBlue.withValues(alpha: 0.12)
                        : AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: vm.isCleanSlate ? AppColors.slateBlue : AppColors.border,
                      width: vm.isCleanSlate ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        vm.isCleanSlate ? Icons.radio_button_checked : Icons.radio_button_off,
                        size: 18,
                        color: vm.isCleanSlate ? AppColors.slateBlue : AppColors.textTertiary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'clean vault (start fresh)',
                                  style: AppTypography.mono(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: AppColors.sage.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                  child: Text(
                                    'recommended',
                                    style: AppTypography.mono(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.sage,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'start with an empty, clean medical locker ready for personal prescriptions.',
                              style: AppTypography.sans(fontSize: 11.5, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Explore Demo Data option
              TactilePressable(
                onTap: () => vm.setCleanSlate(false),
                scaleFactor: 0.98,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: !vm.isCleanSlate
                        ? AppColors.slateBlue.withValues(alpha: 0.12)
                        : AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: !vm.isCleanSlate ? AppColors.slateBlue : AppColors.border,
                      width: !vm.isCleanSlate ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        !vm.isCleanSlate ? Icons.radio_button_checked : Icons.radio_button_off,
                        size: 18,
                        color: !vm.isCleanSlate ? AppColors.slateBlue : AppColors.textTertiary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'explore demo data',
                              style: AppTypography.mono(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'pre-populates sample medications (metformin, omega 3) and adherence logs to explore the interface.',
                              style: AppTypography.sans(fontSize: 11.5, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  // =========================================================================
  // STEP 4: Guided First Medicine & Showcase
  // =========================================================================
  Widget _buildStep5Medicine(OnboardingViewModel vm) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        Text('guided first medicine & showcase', style: AppTypography.headlineMedium),
        const SizedBox(height: 4),
        Text(
          'learn core clinical locker capabilities or stage your first active prescription.',
          style: AppTypography.bodySmall,
        ),
        const SizedBox(height: 16),

        // Capability Showcase (3 Pillars)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('locker capabilities showcase', style: AppTypography.labelMono),
              const SizedBox(height: 12),
              _buildShowcaseTile(
                icon: Icons.restaurant_outlined,
                accentColor: AppColors.sage,
                title: '1. meal-correlated timing',
                description:
                    'intelligently synchronizes medication alerts before food (fasting), with meal, or post-meal according to your circadian schedule.',
              ),
              const SizedBox(height: 10),
              _buildShowcaseTile(
                icon: Icons.warning_amber_rounded,
                accentColor: AppColors.alertRed,
                title: '2. critical alarm bypass',
                description:
                    'life-essential medications ring high-priority wake-locks even during silent mode and deep Android Doze mode.',
              ),
              const SizedBox(height: 10),
              _buildShowcaseTile(
                icon: Icons.inventory_2_outlined,
                accentColor: AppColors.slateBlue,
                title: '3. auto inventory & refill warnings',
                description:
                    'automatically decrements pill stocks upon dose verification and sounds warnings when less than 7 days remain.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 1-Tap Quick Starters
        Text('1-tap quick starters', style: AppTypography.labelMono),
        const SizedBox(height: 4),
        Text(
          'choose a common starter prescription preset, customize one, or skip to enter with an empty locker',
          style: AppTypography.bodySmall.copyWith(fontSize: 12),
        ),
        const SizedBox(height: 10),

        // Preset 1: Vitamin D3
        _buildMedicinePresetCard(
          title: 'Daily Vitamin D3',
          subtitle: '1000 IU · Morning · With Breakfast',
          tag: 'supplement',
          tagColor: AppColors.sage,
          isSelected: vm.firstMedicine?.name == 'vitamin d3',
          onTap: () {
            setState(() => _isCustomMedicineExpanded = false);
            vm.setFirstMedicine(_buildVitaminD3Preset());
          },
        ),
        const SizedBox(height: 8),

        // Preset 2: Metformin
        _buildMedicinePresetCard(
          title: 'Metformin',
          subtitle: '500 mg · Twice Daily · After Meals',
          tag: 'rx · critical',
          tagColor: AppColors.alertRed,
          isSelected: vm.firstMedicine?.name == 'metformin',
          onTap: () {
            setState(() => _isCustomMedicineExpanded = false);
            vm.setFirstMedicine(_buildMetforminPreset());
          },
        ),
        const SizedBox(height: 8),

        // Preset 3: Thyroxine
        _buildMedicinePresetCard(
          title: 'Thyroxine',
          subtitle: '50 mcg · Fasting · 30m Before Breakfast',
          tag: 'rx · fasting',
          tagColor: AppColors.alertAmber,
          isSelected: vm.firstMedicine?.name == 'thyroxine',
          onTap: () {
            setState(() => _isCustomMedicineExpanded = false);
            vm.setFirstMedicine(_buildThyroxinePreset());
          },
        ),
        const SizedBox(height: 8),

        // Preset 4: Custom Medicine
        TactilePressable(
          onTap: () {
            setState(() {
              _isCustomMedicineExpanded = !_isCustomMedicineExpanded;
            });
            if (_isCustomMedicineExpanded) {
              _stageCustomMedicine();
            }
          },
          scaleFactor: 0.98,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _isCustomMedicineExpanded
                  ? AppColors.slateBlue.withValues(alpha: 0.12)
                  : AppColors.surface,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: _isCustomMedicineExpanded ? AppColors.slateBlue : AppColors.border,
                width: _isCustomMedicineExpanded ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _isCustomMedicineExpanded ? Icons.remove_circle_outline : Icons.add_circle_outline,
                  size: 18,
                  color: AppColors.slateBlue,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '+ custom medicine',
                        style: AppTypography.mono(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'input your exact personal medication name, dosage & food correlation',
                        style: AppTypography.sans(fontSize: 11.5, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                Icon(
                  _isCustomMedicineExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),

        // Custom Medicine Expansion Form
        if (_isCustomMedicineExpanded) ...[
          const SizedBox(height: 10),
          _buildCustomMedicineForm(vm),
        ],

        const SizedBox(height: 16),

        // Active Staged Medicine Preview Banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: vm.firstMedicine != null
                ? AppColors.sage.withValues(alpha: 0.1)
                : AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: vm.firstMedicine != null ? AppColors.sage : AppColors.border,
              width: 1.2,
            ),
          ),
          child: Row(
            children: [
              Icon(
                vm.firstMedicine != null ? Icons.medication : Icons.info_outline,
                size: 20,
                color: vm.firstMedicine != null ? AppColors.sage : AppColors.textTertiary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: vm.firstMedicine != null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'staged: ${vm.firstMedicine!.name} (${vm.firstMedicine!.dosage}${vm.firstMedicine!.unit})',
                            style: AppTypography.mono(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'time: ${vm.firstMedicine!.scheduledTime} · ${vm.firstMedicine!.foodTiming} · stock: ${vm.firstMedicine!.currentStock}',
                            style: AppTypography.mono(fontSize: 11, color: AppColors.textSecondary),
                          ),
                        ],
                      )
                    : Text(
                        'no medicine staged (will initialize with clean empty locker)',
                        style: AppTypography.mono(fontSize: 11.5, color: AppColors.textSecondary),
                      ),
              ),
              if (vm.firstMedicine != null)
                TactilePressable(
                  onTap: () {
                    vm.setFirstMedicine(null);
                    setState(() => _isCustomMedicineExpanded = false);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      'clear',
                      style: AppTypography.mono(fontSize: 10.5, color: AppColors.alertRed),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Skip for now option
        Center(
          child: TextButton(
            onPressed: () {
              vm.setFirstMedicine(null);
              setState(() => _isCustomMedicineExpanded = false);
            },
            child: Text(
              'skip for now (continue with clean empty locker)',
              style: AppTypography.mono(
                fontSize: 11.5,
                color: AppColors.textSecondary,
                letterSpacing: -0.1,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildShowcaseTile({
    required IconData icon,
    required Color accentColor,
    required String title,
    required String description,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Icon(icon, size: 15, color: accentColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title.toLowerCase(),
                style: AppTypography.mono(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: AppTypography.sans(fontSize: 11.5, color: AppColors.textSecondary, height: 1.35),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMedicinePresetCard({
    required String title,
    required String subtitle,
    required String tag,
    required Color tagColor,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return TactilePressable(
      onTap: onTap,
      scaleFactor: 0.98,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? tagColor.withValues(alpha: 0.12) : AppColors.surface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? tagColor : AppColors.border,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? Icons.check_circle : Icons.radio_button_off,
              size: 18,
              color: isSelected ? tagColor : AppColors.textTertiary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title.toLowerCase(),
                        style: AppTypography.mono(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: tagColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          tag.toLowerCase(),
                          style: AppTypography.mono(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            color: tagColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle.toLowerCase(),
                    style: AppTypography.sans(fontSize: 11.5, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomMedicineForm(OnboardingViewModel vm) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slateBlue),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('custom prescription configuration', style: AppTypography.labelMono),
          const SizedBox(height: 10),

          // Name & Dosage Inputs
          Row(
            children: [
              Expanded(
                flex: 2,
                child: TextFormField(
                  controller: _customNameController,
                  style: AppTypography.mono(fontSize: 13, color: AppColors.textPrimary),
                  decoration: InputDecoration(
                    labelText: 'medicine name',
                    labelStyle: AppTypography.mono(fontSize: 11, color: AppColors.textSecondary),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    border: OutlineInputBorder(borderSide: BorderSide(color: AppColors.border)),
                  ),
                  onChanged: (_) => _stageCustomMedicine(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 1,
                child: TextFormField(
                  controller: _customDosageController,
                  style: AppTypography.mono(fontSize: 13, color: AppColors.textPrimary),
                  decoration: InputDecoration(
                    labelText: 'dosage',
                    labelStyle: AppTypography.mono(fontSize: 11, color: AppColors.textSecondary),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    border: OutlineInputBorder(borderSide: BorderSide(color: AppColors.border)),
                  ),
                  onChanged: (_) => _stageCustomMedicine(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Unit selection
          Text('dosage unit:', style: AppTypography.mono(fontSize: 11, color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ['mg', 'mcg', 'ml', 'IU', 'pill'].map((u) {
              return CompactChip(
                label: u,
                isSelected: _customUnit == u,
                selectedColor: AppColors.slateBlue,
                onTap: () {
                  setState(() => _customUnit = u);
                  _stageCustomMedicine();
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 10),

          // Format selection
          Text('medicine format:', style: AppTypography.mono(fontSize: 11, color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ['pill', 'capsule', 'drops', 'syrup'].map((f) {
              return CompactChip(
                label: f,
                isSelected: _customFormat == f,
                selectedColor: AppColors.slateBlue,
                onTap: () {
                  setState(() => _customFormat = f);
                  _stageCustomMedicine();
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 10),

          // Food timing selection
          Text('food correlation:', style: AppTypography.mono(fontSize: 11, color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ['before food', 'with meal', 'after food', 'anytime'].map((t) {
              return CompactChip(
                label: t,
                isSelected: _customFoodTiming == t,
                selectedColor: AppColors.slateBlue,
                onTap: () {
                  setState(() => _customFoodTiming = t);
                  _stageCustomMedicine();
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 12),

          // Scheduled Time & Stock
          Row(
            children: [
              Expanded(
                child: TactilePressable(
                  onTap: () => _pickTime(
                    currentTime: _customScheduledTime,
                    onSelected: (time) {
                      setState(() => _customScheduledTime = time);
                      _stageCustomMedicine();
                    },
                  ),
                  scaleFactor: 0.96,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('scheduled time', style: AppTypography.mono(fontSize: 10.5, color: AppColors.textSecondary)),
                        const SizedBox(height: 2),
                        Text(
                          _customScheduledTime,
                          style: AppTypography.mono(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('stock count', style: AppTypography.mono(fontSize: 10.5, color: AppColors.textSecondary)),
                    const SizedBox(height: 4),
                    StepperControl(
                      valueText: '$_customStock units',
                      accentColor: AppColors.slateBlue,
                      onDecrement: () {
                        setState(() => _customStock = (_customStock - 5).clamp(5, 500));
                        _stageCustomMedicine();
                      },
                      onIncrement: () {
                        setState(() => _customStock = (_customStock + 5).clamp(5, 500));
                        _stageCustomMedicine();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Is Critical Switch
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'critical life-essential medicine (wake-lock alert)',
                style: AppTypography.mono(fontSize: 11, color: AppColors.textSecondary),
              ),
              CompactSwitch(
                value: _customIsCritical,
                activeThumbColor: AppColors.alertRed,
                onChanged: (val) {
                  setState(() => _customIsCritical = val);
                  _stageCustomMedicine();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // Bottom Action Bar
  // =========================================================================
  Widget _buildBottomActionBar(OnboardingViewModel vm) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            // Back button
            if (vm.currentStep > 0) ...[
              Expanded(
                flex: 1,
                child: OutlinedButton(
                  onPressed: vm.isLoading ? null : vm.prevStep,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: BorderSide(color: AppColors.border, width: 1.2),
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                  ),
                  child: Text(
                    '← back',
                    style: AppTypography.mono(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],

            // Next / Finish button
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: vm.isLoading
                    ? null
                    : () {
                        if (vm.isLastStep) {
                          vm.completeOnboarding(
                            context,
                            onComplete: widget.onComplete,
                            isReplay: widget.isReplay,
                          );
                        } else {
                          vm.nextStep();
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.slateBlue,
                  foregroundColor: AppColors.onPrimary,
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                ),
                child: vm.isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(AppColors.onPrimary),
                        ),
                      )
                    : Text(
                        vm.isLastStep
                            ? (widget.isReplay ? 'save changes & return →' : 'initialize vault & enter →')
                            : _getNextButtonLabel(vm.currentStep),
                        style: AppTypography.mono(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.onPrimary,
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
