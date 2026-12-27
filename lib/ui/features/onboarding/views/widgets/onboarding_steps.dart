import 'package:material_ui/material_ui.dart';
import '../../../../../domain/models/clock_time.dart';
import '../../../../../domain/models/domain_bounds.dart';
import '../../../../../domain/models/medicine.dart';
import '../../../../../domain/models/user_settings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';
import '../../../../core/widgets/compact_switch.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../../../core/widgets/icon_tile_badge.dart';
import '../../../../core/widgets/medicine_format_icon.dart';
import '../../../../core/widgets/stepper_control.dart';
import '../../../../core/widgets/themed_time_picker.dart';
import '../../view_models/onboarding_view_model.dart';

String formatOnboardingMl(int value) {
  final s = value.toString();
  if (s.length <= 3) return s;
  return '${s.substring(0, s.length - 3)},${s.substring(s.length - 3)}';
}

/// Step 1: explicit daily routine pickers, water goal presets, expandable
/// weight/activity/calorie calculator, and meal-pause controls.
class OnboardingRoutineStep extends StatefulWidget {
  final OnboardingViewModel vm;

  const OnboardingRoutineStep({super.key, required this.vm});

  @override
  State<OnboardingRoutineStep> createState() => _OnboardingRoutineStepState();
}

class _OnboardingRoutineStepState extends State<OnboardingRoutineStep> {
  bool _showCalculator = false;

  void _ensureFormulaTarget() {
    if (widget.vm.settings.customTargetWaterMl != null) {
      widget.vm.updateCustomTarget(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final colors = AppColors.of(context);
    final s = vm.settings;
    final issues = vm.circadianValidationIssues;
    final currentTarget = s.effectiveDailyTargetMl;
    final isCustom = s.customTargetWaterMl != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            'your day & water',
            style: AppTypography.headlineLarge.copyWith(
              color: colors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'set your real meal and sleep times. water pauses gently around meals and doses anchor to them.',
          style: AppTypography.bodySmall.copyWith(
            color: colors.textSecondary,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              _TimeRow(
                icon: Icons.wb_sunny_outlined,
                accent: colors.slateBlue,
                label: 'wake up',
                time: s.wakeTime,
                onPick: (t) => vm.updateRoutineTimes(wake: t),
              ),
              _divider(colors),
              _TimeRow(
                icon: Icons.wb_twilight_rounded,
                accent: colors.alertAmber,
                label: 'breakfast',
                time: s.breakfastTime,
                onPick: (t) => vm.updateRoutineTimes(breakfast: t),
              ),
              _divider(colors),
              _TimeRow(
                icon: Icons.restaurant_rounded,
                accent: colors.alertAmber,
                label: 'lunch',
                time: s.lunchTime,
                onPick: (t) => vm.updateRoutineTimes(lunch: t),
              ),
              _divider(colors),
              _TimeRow(
                icon: Icons.nights_stay_outlined,
                accent: colors.alertAmber,
                label: 'dinner',
                time: s.dinnerTime,
                onPick: (t) => vm.updateRoutineTimes(dinner: t),
              ),
              _divider(colors),
              _TimeRow(
                icon: Icons.bedtime_outlined,
                accent: colors.slateBlue,
                label: 'sleep',
                time: s.sleepTime,
                onPick: (t) => vm.updateRoutineTimes(sleep: t),
              ),
            ],
          ),
        ),
        if (issues.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.alertAmberMuted,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 16,
                  color: colors.alertAmber,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    issues.first.toLowerCase(),
                    style: AppTypography.bodySmall.copyWith(
                      color: colors.alertAmber,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconTileBadge(
                    icon: Icons.water_drop_rounded,
                    color: colors.slateBlue,
                    size: 30,
                    iconSize: 16,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'daily water goal',
                          style: AppTypography.headlineSmall.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                        Text(
                          isCustom
                              ? 'custom target'
                              : 'from weight, activity & calories',
                          style: AppTypography.sans(
                            fontSize: 11.5,
                            color: colors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${formatOnboardingMl(currentTarget)} ml',
                    style: AppTypography.mono(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: colors.slateBlue,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 2,
                children: UserSettings.waterGoalPresetsMl.map((ml) {
                  return CompactChip(
                    label: '${formatOnboardingMl(ml)} ml',
                    semanticLabel: '$ml ml daily water goal',
                    isSelected: currentTarget == ml,
                    selectedColor: colors.slateBlue,
                    onTap: () => vm.updateCustomTarget(ml),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              FocusableSurface(
                shrinkWrap: false,
                semanticLabel: 'calculate by weight and activity',
                haptic: SurfaceHaptic.selection,
                borderRadius: BorderRadius.circular(12),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                onTap: () => setState(() => _showCalculator = !_showCalculator),
                child: Row(
                  children: [
                    Icon(
                      Icons.tune_rounded,
                      size: 16,
                      color: colors.slateBlue,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'calculate by weight & activity',
                        style: AppTypography.sans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: colors.slateBlue,
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: _showCalculator ? 0.5 : 0.0,
                      duration: AppMotion.durationOf(context, AppMotion.fast),
                      curve: AppMotion.curve,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: colors.slateBlue,
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedSize(
                duration: AppMotion.durationOf(context, AppMotion.medium),
                curve: AppMotion.curve,
                alignment: Alignment.topCenter,
                child: !_showCalculator
                    ? const SizedBox(width: double.infinity, height: 0)
                    : Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.surfaceElevated,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _FormulaStepperRow(
                                label: 'weight',
                                valueText: '${s.bodyWeightKg.round()} kg',
                                onDecrement:
                                    s.bodyWeightKg > DomainBounds.minBodyWeightKg
                                        ? () {
                                            _ensureFormulaTarget();
                                            vm.updateWeight(
                                              (s.bodyWeightKg - 1).clamp(
                                                DomainBounds.minBodyWeightKg,
                                                DomainBounds.maxBodyWeightKg,
                                              ),
                                            );
                                          }
                                        : null,
                                onIncrement:
                                    s.bodyWeightKg < DomainBounds.maxBodyWeightKg
                                        ? () {
                                            _ensureFormulaTarget();
                                            vm.updateWeight(
                                              (s.bodyWeightKg + 1).clamp(
                                                DomainBounds.minBodyWeightKg,
                                                DomainBounds.maxBodyWeightKg,
                                              ),
                                            );
                                          }
                                        : null,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'activity',
                                style: AppTypography.sans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 6,
                                runSpacing: 2,
                                children: DomainBounds.validActivityLevels
                                    .map((level) {
                                  return CompactChip(
                                    label: level,
                                    isSelected: !isCustom &&
                                        s.activityLevel == level,
                                    selectedColor: colors.slateBlue,
                                    onTap: () {
                                      _ensureFormulaTarget();
                                      vm.updateActivity(level);
                                    },
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 10),
                              _FormulaStepperRow(
                                label: 'calories / day',
                                valueText: '${s.calorieTarget} kcal',
                                onDecrement:
                                    s.calorieTarget > DomainBounds.minCalorieTarget
                                        ? () {
                                            _ensureFormulaTarget();
                                            vm.updateCalorie(
                                              (s.calorieTarget - 100).clamp(
                                                DomainBounds.minCalorieTarget,
                                                DomainBounds.maxCalorieTarget,
                                              ),
                                            );
                                          }
                                        : null,
                                onIncrement:
                                    s.calorieTarget < DomainBounds.maxCalorieTarget
                                        ? () {
                                            _ensureFormulaTarget();
                                            vm.updateCalorie(
                                              (s.calorieTarget + 100).clamp(
                                                DomainBounds.minCalorieTarget,
                                                DomainBounds.maxCalorieTarget,
                                              ),
                                            );
                                          }
                                        : null,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'formula: weight × 35 + (calories ÷ 100) × 15 + activity bonus (+0 / +200 / +450 ml)',
                                style: AppTypography.sans(
                                  fontSize: 11,
                                  color: colors.textTertiary,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 12),
              _divider(colors),
              const SizedBox(height: 10),
              Text(
                'pause before meals',
                style: AppTypography.sans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 2,
                children: const [0, 15, 30, 45].map((m) {
                  return CompactChip(
                    label: m == 0 ? 'off' : '${m}m',
                    semanticLabel: m == 0
                        ? 'no pause before meals'
                        : 'pause $m minutes before meals',
                    isSelected: s.pauseBeforeMealMinutes == m,
                    selectedColor: colors.alertAmber,
                    onTap: () => vm.updateMealPause(pre: m),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              Text(
                'pause after meals',
                style: AppTypography.sans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 2,
                children: const [15, 30, 45, 60].map((m) {
                  return CompactChip(
                    label: '${m}m',
                    semanticLabel: 'pause $m minutes after meals',
                    isSelected: s.pauseAfterMealMinutes == m,
                    selectedColor: colors.alertAmber,
                    onTap: () => vm.updateMealPause(post: m),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Step 2: real multi-medicine staging using the app's actual [MedicineFormModal].
class OnboardingMedicinesStep extends StatelessWidget {
  final OnboardingViewModel vm;
  final bool isReplay;
  final VoidCallback onAddMedicine;
  final ValueChanged<Medicine> onEditMedicine;

  const OnboardingMedicinesStep({
    super.key,
    required this.vm,
    required this.isReplay,
    required this.onAddMedicine,
    required this.onEditMedicine,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final meds = vm.stagedMedicines;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            'add your medicines',
            style: AppTypography.headlineLarge.copyWith(
              color: colors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'add your medicines. pick multiple meal slots in the form.',
          style: AppTypography.bodySmall.copyWith(
            color: colors.textSecondary,
            height: 1.45,
          ),
        ),
        if (isReplay) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.sageMuted,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.shield_outlined, size: 16, color: colors.sage),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'adds to your list; existing meds and logs stay as they are.',
                    style: AppTypography.bodySmall.copyWith(
                      color: colors.sage,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (meds.isNotEmpty) ...[
          Container(
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Column(
              children: [
                for (int i = 0; i < meds.length; i++) ...[
                  if (i > 0) _divider(colors),
                  _StagedMedicineRow(
                    medicine: meds[i],
                    onEdit: () => onEditMedicine(meds[i]),
                    onRemove: () => vm.removeStagedMedicine(meds[i].id),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        FocusableSurface(
          shrinkWrap: false,
          semanticLabel: meds.isEmpty ? 'add your first medicine' : 'add another medicine',
          haptic: SurfaceHaptic.tap,
          borderRadius: BorderRadius.circular(14),
          decoration: BoxDecoration(
            color: colors.sageMuted,
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          onTap: onAddMedicine,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_rounded, size: 19, color: colors.sage),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  meds.isEmpty ? 'add medicine' : 'add another medicine',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.sans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: colors.sage,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                meds.isEmpty
                    ? 'nothing added yet'
                    : '${meds.length} ${meds.length == 1 ? 'schedule' : 'schedules'} ready to save',
                style: AppTypography.sans(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                meds.isEmpty
                    ? 'add one now, or skip and set it up later in meds.'
                    : 'tap a medicine above to edit it, or keep adding more before continuing.',
                style: AppTypography.bodySmall.copyWith(
                  color: colors.textSecondary,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Step 3: personal water cup sizes, optional real first glass, and OS permissions.
class OnboardingWaterAndAlertsStep extends StatelessWidget {
  final OnboardingViewModel vm;

  const OnboardingWaterAndAlertsStep({super.key, required this.vm});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final s = vm.settings;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            'cups & reminders',
            style: AppTypography.headlineLarge.copyWith(
              color: colors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'set your cup sizes and turn on reminders.',
          style: AppTypography.bodySmall.copyWith(
            color: colors.textSecondary,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'your water cups',
                style: AppTypography.sans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              _CupSizeRow(
                icon: Icons.local_cafe_outlined,
                label: 'mug',
                valueMl: s.waterContainerSmallMl,
                onChanged: (v) => vm.updateContainerSizes(smallMl: v),
              ),
              const SizedBox(height: 8),
              _CupSizeRow(
                icon: Icons.water_drop_rounded,
                label: 'glass',
                valueMl: s.waterContainerMediumMl,
                onChanged: (v) => vm.updateContainerSizes(mediumMl: v),
              ),
              const SizedBox(height: 8),
              _CupSizeRow(
                icon: Icons.local_drink_outlined,
                label: 'bottle',
                valueMl: s.waterContainerLargeMl,
                onChanged: (v) => vm.updateContainerSizes(largeMl: v),
              ),
              const SizedBox(height: 12),
              _divider(colors),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'log your first glass now',
                          style: AppTypography.bodyMedium.copyWith(
                            fontWeight: FontWeight.w500,
                            color: colors.textPrimary,
                          ),
                        ),
                        Text(
                          'adds ${s.waterContainerMediumMl} ml when you finish setup',
                          style: AppTypography.sans(
                            fontSize: 11.5,
                            color: colors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  CompactSwitch(
                    semanticLabel: 'log your first glass now',
                    value: vm.logFirstGlass,
                    activeTrackColor: colors.slateBlue,
                    onChanged: vm.setLogFirstGlass,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              _PermissionRow(
                icon: Icons.notifications_none_rounded,
                accent: colors.alertAmber,
                title: 'notifications',
                subtitle: 'dose and water reminders',
                granted: vm.isNotificationGranted,
                onEnable: vm.requestNotificationPermission,
              ),
              _divider(colors),
              _PermissionRow(
                icon: Icons.alarm_rounded,
                accent: colors.slateBlue,
                title: 'exact alarms',
                subtitle: 'rings on time when phone sleeps',
                granted: vm.canScheduleExactAlarms,
                onEnable: vm.requestExactAlarmPermission,
              ),
              _divider(colors),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    IconTileBadge(
                      icon: Icons.lock_outline_rounded,
                      color: colors.sage,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'app lock',
                            style: AppTypography.bodyMedium.copyWith(
                              fontWeight: FontWeight.w500,
                              color: colors.textPrimary,
                            ),
                          ),
                          Text(
                            'optional biometric unlock',
                            style: AppTypography.sans(
                              fontSize: 11.5,
                              color: colors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    CompactSwitch(
                      semanticLabel: 'enable app lock',
                      value: s.biometricLockEnabled,
                      activeTrackColor: colors.sage,
                      onChanged: (next) => vm.updateBiometricLock(next),
                    ),
                  ],
                ),
              ),
              if (vm.biometricLockError != null) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    vm.biometricLockError!.toLowerCase(),
                    style: AppTypography.bodySmall.copyWith(
                      color: colors.alertRed,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

Widget _divider(AppColorTokens colors) => Divider(
      height: 1,
      color: colors.textPrimary.withValues(alpha: 0.06),
    );

class _TimeRow extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String label;
  final String time;
  final ValueChanged<String> onPick;

  const _TimeRow({
    required this.icon,
    required this.accent,
    required this.label,
    required this.time,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return FocusableSurface(
      shrinkWrap: false,
      semanticLabel: '$label time $time',
      borderRadius: BorderRadius.circular(12),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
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
          Icon(icon, size: 17, color: accent),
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
          const SizedBox(width: 4),
          Icon(Icons.chevron_right_rounded, size: 18, color: colors.textTertiary),
        ],
      ),
    );
  }
}

class _StagedMedicineRow extends StatelessWidget {
  final Medicine medicine;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  const _StagedMedicineRow({
    required this.medicine,
    required this.onEdit,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final meta = [
      if (medicine.hasExplicitDose) medicine.displayDose,
      medicine.scheduledTime,
      medicine.shortFoodTiming,
    ].join(' · ');

    return Row(
      children: [
        Expanded(
          child: FocusableSurface(
            shrinkWrap: false,
            semanticLabel: 'edit ${medicine.name}',
            borderRadius: BorderRadius.circular(12),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            onTap: onEdit,
            child: Row(
              children: [
                MedicineFormatIcon(
                  format: medicine.format,
                  isUrgent: medicine.isCritical,
                  size: 32,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        medicine.name.toLowerCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.mono(
                          fontSize: 11.5,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        IconButton(
          tooltip: 'remove ${medicine.name}',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: onRemove,
          icon: Icon(
            Icons.close_rounded,
            size: 18,
            color: colors.textTertiary,
          ),
        ),
      ],
    );
  }
}

class _FormulaStepperRow extends StatelessWidget {
  final String label;
  final String valueText;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;

  const _FormulaStepperRow({
    required this.label,
    required this.valueText,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final stack = AppMotion.isLargeText(context) ||
        MediaQuery.sizeOf(context).width < 360;
    final labelWidget = Text(
      label,
      style: AppTypography.bodySmall.copyWith(
        color: colors.textPrimary,
        fontWeight: FontWeight.w500,
      ),
    );
    final stepper = StepperControl(
      itemLabel: label,
      valueText: valueText,
      accentColor: colors.slateBlue,
      onDecrement: onDecrement,
      onIncrement: onIncrement,
    );

    if (stack) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          labelWidget,
          const SizedBox(height: 6),
          Align(alignment: Alignment.centerRight, child: stepper),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: labelWidget),
        stepper,
      ],
    );
  }
}

class _CupSizeRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final int valueMl;
  final ValueChanged<int> onChanged;

  const _CupSizeRow({
    required this.icon,
    required this.label,
    required this.valueMl,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final stack = AppMotion.isLargeText(context) ||
        MediaQuery.sizeOf(context).width < 360;
    final labelRow = Row(
      children: [
        Icon(icon, size: 17, color: colors.slateBlue),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: AppTypography.bodyMedium.copyWith(color: colors.textPrimary),
          ),
        ),
      ],
    );
    final stepper = StepperControl(
      itemLabel: '$label size',
      valueText: '$valueMl ml',
      accentColor: colors.slateBlue,
      onDecrement: valueMl > 50 ? () => onChanged(valueMl - 25) : null,
      onIncrement: valueMl < 1500 ? () => onChanged(valueMl + 25) : null,
    );

    if (stack) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          labelRow,
          const SizedBox(height: 6),
          Align(alignment: Alignment.centerRight, child: stepper),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: labelRow),
        stepper,
      ],
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final bool granted;
  final VoidCallback onEnable;

  const _PermissionRow({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.onEnable,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          IconTileBadge(icon: icon, color: granted ? colors.sage : accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w500,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: AppTypography.sans(
                    fontSize: 11.5,
                    color: colors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (granted)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: colors.sageMuted,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'allowed',
                style: AppTypography.sans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: colors.sage,
                ),
              ),
            )
          else
            FocusableSurface(
              semanticLabel: 'turn on $title',
              haptic: SurfaceHaptic.tap,
              borderRadius: BorderRadius.circular(999),
              decoration: BoxDecoration(
                color: colors.slateBlueMuted,
                borderRadius: BorderRadius.circular(999),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              onTap: onEnable,
              child: Text(
                'turn on',
                style: AppTypography.sans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: colors.slateBlue,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
