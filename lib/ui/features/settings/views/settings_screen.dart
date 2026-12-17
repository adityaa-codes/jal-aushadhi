import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/compact_chip.dart';
import '../../../core/widgets/offline_badge.dart';
import '../../../core/widgets/stepper_control.dart';
import '../../../core/widgets/tactile_pressable.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/compact_switch.dart';
import '../../../../data/services/notification_service.dart';
import '../../../../data/services/vibration_service.dart';
import '../../../../data/services/clinical_report_service.dart';
import '../../../../data/services/biometric_service.dart';
import '../../../../data/services/backup_service.dart';
import '../../../../data/repositories/medicine_repository.dart';
import '../../onboarding/views/onboarding_screen.dart';
import '../view_models/settings_view_model.dart';

class SettingsScreen extends StatefulWidget {
  final SettingsViewModel viewModel;
  final VoidCallback? onVaultRestored;

  const SettingsScreen({
    super.key,
    required this.viewModel,
    this.onVaultRestored,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.loadSettings();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.viewModel, ThemeController.instance]),
      builder: (context, _) {
        final vm = widget.viewModel;

        return Scaffold(
          body: SafeArea(
            child: RefreshIndicator(
              color: AppColors.slateBlue,
              backgroundColor: AppColors.surface,
              onRefresh: vm.loadSettings,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                children: [
                  // 1. Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('settings', style: AppTypography.headlineMedium),
                          const SizedBox(height: 2),
                          Text(
                            'offline vault',
                            style: AppTypography.labelMono.copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                      OfflineBadge(text: 'offline', dotColor: AppColors.sage),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // 2. Appearance Section
                  _buildThemeSection(vm),
                  const SizedBox(height: 14),

                  // 3. Hydration Formula & Body Metrics
                  _buildFormulaSection(vm),
                  const SizedBox(height: 14),

                  // 4. Daily Rhythm & Meal Schedule (Hydration Cadence)
                  _buildRhythmSection(vm),
                  const SizedBox(height: 14),

                  // 5. Offline Alarm & Notification Engine
                  _buildNotificationSection(vm),
                  const SizedBox(height: 14),

                  // 6. Clinical Summary PDF Export (Doctor Consultation)
                  _buildClinicalReportSection(vm),
                  const SizedBox(height: 14),

                  // 7. Offline Database & Security Vault
                  _buildDatabaseSection(vm),
                  const SizedBox(height: 14),

                  // 8. About, Legal & Open Source Credits
                  _buildAboutAndCreditsSection(vm),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildThemeSection(SettingsViewModel vm) {
    final isDark = ThemeController.instance.isDarkMode;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('appearance', style: AppTypography.headlineSmall),
              const SizedBox(height: 2),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Text(
                  isDark ? 'dark mode' : 'white mode',
                  key: ValueKey<bool>(isDark),
                  style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary),
                ),
              ),
            ],
          ),
          Row(
            children: [
              CompactChip(
                label: 'dark',
                isSelected: isDark,
                selectedColor: AppColors.borderFocused,
                onTap: () {
                  if (!isDark) {
                    ThemeController.instance.setMode(ThemeMode.dark);
                    vm.updateSettings(vm.settings.copyWith(themeMode: 'dark'));
                  }
                },
              ),
              const SizedBox(width: 6),
              CompactChip(
                label: 'white',
                isSelected: !isDark,
                selectedColor: AppColors.sage,
                onTap: () {
                  if (isDark) {
                    ThemeController.instance.setMode(ThemeMode.light);
                    vm.updateSettings(vm.settings.copyWith(themeMode: 'light'));
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFormulaSection(SettingsViewModel vm) {
    final s = vm.settings;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('body metrics', style: AppTypography.headlineSmall),
          const SizedBox(height: 12),

          // Body weight stepper
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('weight', style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                    Text('35 ml/kg baseline', style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              StepperControl(
                valueText: '${s.bodyWeightKg.round()} kg',
                onDecrement: () {
                  if (s.bodyWeightKg > 30) {
                    vm.updateSettings(s.copyWith(bodyWeightKg: s.bodyWeightKg - 1));
                  }
                },
                onIncrement: () {
                  vm.updateSettings(s.copyWith(bodyWeightKg: s.bodyWeightKg + 1));
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 12),

          // Calorie target stepper
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('calories', style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                    Text('+0.15 ml/kcal metabolic', style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              StepperControl(
                valueText: '${s.calorieTarget} kcal',
                onDecrement: () {
                  if (s.calorieTarget > 1000) {
                    vm.updateSettings(s.copyWith(calorieTarget: s.calorieTarget - 100));
                  }
                },
                onIncrement: () {
                  vm.updateSettings(s.copyWith(calorieTarget: s.calorieTarget + 100));
                },
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Activity chips
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('activity:', style: AppTypography.mono(fontSize: 12.5, color: AppColors.textSecondary)),
              const SizedBox(height: 8),
              Row(
                children: ['sedentary', 'moderate', 'intense'].map((lvl) {
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2.5),
                      child: CompactChip(
                        label: lvl,
                        isSelected: s.activityLevel == lvl,
                        selectedColor: AppColors.slateBlue,
                        onTap: () => vm.updateSettings(s.copyWith(activityLevel: lvl)),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Resulting formula card
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.slateBlueMuted.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.slateBlue.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('target:', style: AppTypography.labelMono),
                    Text(
                      '${s.computedDailyTargetMl} ml/day',
                      style: AppTypography.mono(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.slateBlueLight),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '(${s.bodyWeightKg.round()}kg × 35ml) + (${s.calorieTarget}kcal × 0.15ml)',
                  style: AppTypography.mono(fontSize: 11.5, color: AppColors.textTertiary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHydrationCadenceSection(SettingsViewModel vm) {
    final s = vm.settings;

    return Container(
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
              Expanded(
                child: Text('schedule & hydration', style: AppTypography.headlineSmall, overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: 8),
              Text(
                '${s.wakeTime} - ${s.sleepTime}',
                style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Wake / Sleep card
          Row(
            children: [
              Expanded(
                child: _buildTimeChip(
                  label: 'wake',
                  time: s.wakeTime,
                  onTap: () => _pickTime(s.wakeTime, (val) => vm.updateSettings(s.copyWith(wakeTime: val))),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildTimeChip(
                  label: 'sleep',
                  time: s.sleepTime,
                  onTap: () => _pickTime(s.sleepTime, (val) => vm.updateSettings(s.copyWith(sleepTime: val))),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Meals row
          Row(
            children: [
              Expanded(
                child: _buildTimeChip(
                  label: 'breakfast',
                  time: s.breakfastTime,
                  onTap: () => _pickTime(s.breakfastTime, (val) => vm.updateSettings(s.copyWith(breakfastTime: val))),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildTimeChip(
                  label: 'lunch',
                  time: s.lunchTime,
                  onTap: () => _pickTime(s.lunchTime, (val) => vm.updateSettings(s.copyWith(lunchTime: val))),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildTimeChip(
                  label: 'dinner',
                  time: s.dinnerTime,
                  onTap: () => _pickTime(s.dinnerTime, (val) => vm.updateSettings(s.copyWith(dinnerTime: val))),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 10),

          // 1. Configurable Pre-Meal Pause Selector
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('pre-meal pause',
                      style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                  Text('${s.pauseBeforeMealMinutes}m buffer',
                      style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary)),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                'pauses water reminders before breakfast, lunch, and dinner',
                style: AppTypography.mono(fontSize: 11.5, color: AppColors.textTertiary),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [0, 15, 30, 45, 60].map((mins) {
                  return CompactChip(
                    label: '${mins}m',
                    isSelected: s.pauseBeforeMealMinutes == mins,
                    selectedColor: AppColors.slateBlue,
                    onTap: () => vm.updateSettings(s.copyWith(pauseBeforeMealMinutes: mins)),
                  );
                }).toList(),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 2. Configurable Post-Meal Pause Selector
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('post-meal pause',
                      style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                  Text('${s.pauseAfterMealMinutes}m buffer',
                      style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary)),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                'digestion rest window after meals before next hydration reminder',
                style: AppTypography.mono(fontSize: 11.5, color: AppColors.textTertiary),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [0, 15, 30, 45, 60].map((mins) {
                  return CompactChip(
                    label: '${mins}m',
                    isSelected: s.pauseAfterMealMinutes == mins,
                    selectedColor: AppColors.slateBlue,
                    onTap: () => vm.updateSettings(s.copyWith(pauseAfterMealMinutes: mins)),
                  );
                }).toList(),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 10),

          // 3. Overrideable Target Water Intake Control
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                'target water intake',
                                style: AppTypography.mono(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (s.customTargetWaterMl != null) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.slateBlueMuted,
                                  borderRadius: BorderRadius.circular(3),
                                  border: Border.all(color: AppColors.slateBlue.withValues(alpha: 0.4)),
                                ),
                                child: Text(
                                  'custom',
                                  style: AppTypography.mono(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.slateBlue),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.customTargetWaterMl != null
                              ? 'formula: ${s.computedDailyTargetMl} ml (overridden)'
                              : 'formula-based: ${s.computedDailyTargetMl} ml',
                          style: AppTypography.mono(fontSize: 11.5, color: AppColors.textTertiary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StepperControl(
                    valueText: '${s.effectiveDailyTargetMl} ml',
                    onDecrement: () {
                      final current = s.effectiveDailyTargetMl;
                      if (current > 500) {
                        vm.updateSettings(s.copyWith(customTargetWaterMl: current - 100));
                      }
                    },
                    onIncrement: () {
                      final current = s.effectiveDailyTargetMl;
                      if (current < 8000) {
                        vm.updateSettings(s.copyWith(customTargetWaterMl: current + 100));
                      }
                    },
                  ),
                ],
              ),
              if (s.customTargetWaterMl != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TactilePressable(
                    onTap: () {
                      vm.updateSettings(s.copyWith(clearCustomTarget: true));
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.refresh, size: 12, color: AppColors.textSecondary),
                          const SizedBox(width: 4),
                          Text(
                            'reset to formula (${s.computedDailyTargetMl} ml)',
                            style: AppTypography.mono(fontSize: 11, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRhythmSection(SettingsViewModel vm) => _buildHydrationCadenceSection(vm);

  Widget _buildTimeChip({required String label, required String time, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppTypography.mono(fontSize: 11, color: AppColors.textTertiary)),
            const SizedBox(height: 2),
            Text(time, style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertsSection(SettingsViewModel vm) {
    final s = vm.settings;

    return Container(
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
              Text('reminders & alarm audio', style: AppTypography.headlineSmall),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('alarm sound', style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                    Text('sound on silent · high-priority audio stream',
                        style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary)),
                  ],
                ),
              ),
              CompactSwitch(
                value: s.soundEnabled,
                activeThumbColor: AppColors.sage,
                activeTrackColor: AppColors.sageMuted,
                onChanged: (val) {
                  vm.updateSettings(s.copyWith(soundEnabled: val));
                  if (val) VibrationService.instance.tap();
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('physical haptics', style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                    Text('tactile motor vibration patterns for doses and water reminders',
                        style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary)),
                  ],
                ),
              ),
              CompactSwitch(
                value: s.hapticsEnabled,
                activeThumbColor: AppColors.sage,
                activeTrackColor: AppColors.sageMuted,
                onChanged: (val) {
                  vm.updateSettings(s.copyWith(hapticsEnabled: val));
                  VibrationService.instance.setEnabled(val);
                  if (val) VibrationService.instance.selection();
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Icon(Icons.bolt, size: 14, color: AppColors.sage),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'full-screen critical alarms',
                        style: AppTypography.mono(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                      ),
                      Text(
                        'alarm stream · bypasses dnd & silent mode for vital reminders',
                        style: AppTypography.mono(fontSize: 11.5, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TactilePressable(
            onTap: () async {
              VibrationService.instance.alert();
              await NotificationService.instance.showImmediateAlert(
                id: 8888,
                title: 'dose & hydration alarm test',
                body: 'loud alarm + motor pattern (bypasses silent)',
              );
              if (mounted) {
                AppFeedback.showToast(context, 'fired alarm alert + vibration');
              }
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.slateBlue),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.notifications_active_outlined, size: 16, color: AppColors.slateBlueLight),
                  const SizedBox(width: 8),
                  Text('test alarm & vibration',
                      style: AppTypography.mono(fontSize: 12.5, color: AppColors.slateBlueLight, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildActionBtn(
                  label: 'battery guide',
                  onTap: () => _showBatteryOptimizationDialog(vm),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildActionBtn(
                  label: 'reschedule all',
                  onTap: () async {
                    await vm.rescheduleAllAlarms();
                    if (mounted) {
                      AppFeedback.showToast(context, 'rescheduled all water & med alarms');
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationSection(SettingsViewModel vm) => _buildAlertsSection(vm);

  Widget _buildClinicalReportSection(SettingsViewModel vm) {
    return Container(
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
              Text('doctor report', style: AppTypography.headlineSmall),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text('pdf · clinical summary',
                    style: AppTypography.mono(fontSize: 11, color: AppColors.textTertiary)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'export 1-page adherence summary for physician consultations',
            style: AppTypography.mono(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          TactilePressable(
            onTap: _exportDoctorPdf,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.sage),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.picture_as_pdf_outlined, size: 16, color: AppColors.sageLight),
                  const SizedBox(width: 8),
                  Text('preview & print doctor pdf',
                      style: AppTypography.mono(fontSize: 12.5, color: AppColors.sageLight, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDatabaseSection(SettingsViewModel vm) {
    final stats = vm.storageStats;
    final total = stats['totalRecords'] ?? 0;
    final kb = stats['estimatedKb'] ?? 0;
    final s = vm.settings;

    return Container(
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
              Text('vault', style: AppTypography.headlineSmall),
              Text('$kb kb · $total records', style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'sqlite · 100% offline vault with sha-256 integrity',
            style: AppTypography.mono(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),

          // Biometric lock toggle
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('biometric lock', style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                  Text('fingerprint / face ID vault unlock', style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary)),
                ],
              ),
              CompactSwitch(
                value: s.biometricLockEnabled,
                activeThumbColor: AppColors.sage,
                activeTrackColor: AppColors.sageMuted,
                onChanged: (val) async {
                  if (val) {
                    final ok = await BiometricService.instance.authenticate(reason: 'enable biometric vault lock');
                    if (!ok) return;
                  }
                  vm.updateSettings(s.copyWith(biometricLockEnabled: val));
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: _buildActionBtn(
                  label: 'export',
                  onTap: () => _exportBackup(vm),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildActionBtn(
                  label: 'restore',
                  onTap: () => _restoreBackupDialog(vm),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: InkWell(
              onTap: () => _confirmClear(vm),
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.alertRed.withValues(alpha: 0.5)),
                ),
                alignment: Alignment.center,
                child: Text(
                  'clear all data',
                  style: AppTypography.mono(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.alertRed),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionBtn({required String label, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.border),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: AppTypography.mono(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
        ),
      ),
    );
  }

  Future<void> _pickTime(String current, Function(String) onPicked) async {
    final parts = current.split(':');
    final initial = TimeOfDay(hour: int.tryParse(parts[0]) ?? 8, minute: int.tryParse(parts[1]) ?? 0);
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
      final h = picked.hour.toString().padLeft(2, '0');
      final m = picked.minute.toString().padLeft(2, '0');
      onPicked('$h:$m');
    }
  }

  Future<void> _exportBackup(SettingsViewModel vm) async {
    VibrationService.instance.selection();
    try {
      final export = await vm.exportBackupWithDetails();
      await Clipboard.setData(ClipboardData(text: export.jsonString));

      // Trigger high-priority system local notification
      await NotificationService.instance.showVaultNotification(
        title: 'vault backup exported',
        body: 'saved ${export.fileName} (${(export.byteLength / 1024).toStringAsFixed(1)} kb, ${export.medicineCount} meds, ${export.doseLogCount} doses, ${export.waterLogCount} water logs).',
      );

      if (mounted) {
        AppFeedback.showToast(
          context,
          'backup exported (${(export.byteLength / 1024).toStringAsFixed(1)} kb) & notification sent',
        );
        _showExportCompleteDialog(export);
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.showToast(context, 'export error: $e');
      }
    }
  }

  void _showExportCompleteDialog(VaultExportDetails export) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(
          side: BorderSide(color: AppColors.border, width: 1.2),
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.sageMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.sage.withValues(alpha: 0.3)),
              ),
              child: Icon(Icons.check_circle_outline, size: 22, color: AppColors.sage),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'vault backup exported',
                style: AppTypography.headlineSmall.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'verified offline snapshot generated & copied to clipboard.',
                style: AppTypography.mono(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('file', style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary)),
                        Text(export.fileName, style: AppTypography.mono(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('size', style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary)),
                        Text('${(export.byteLength / 1024).toStringAsFixed(1)} kb (${export.byteLength} b)', style: AppTypography.mono(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.sage)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('records', style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary)),
                        Text('${export.medicineCount} meds · ${export.doseLogCount} doses · ${export.waterLogCount} water', style: AppTypography.mono(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Divider(height: 12),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text('sha-256: ', style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary)),
                        Expanded(
                          child: Text(
                            export.checksum,
                            style: AppTypography.mono(fontSize: 12, color: AppColors.slateBlue),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: export.checksum));
                            AppFeedback.showToast(context, 'checksum copied');
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            margin: const EdgeInsets.only(left: 6),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.copy, size: 12, color: AppColors.textSecondary),
                                const SizedBox(width: 4),
                                Text('copy', style: AppTypography.mono(fontSize: 11, color: AppColors.textSecondary)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: AppColors.sage),
              foregroundColor: AppColors.sage,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            onPressed: () async {
              try {
                await Printing.sharePdf(
                  bytes: utf8.encode(export.jsonString),
                  filename: export.fileName,
                );
              } catch (e) {
                if (mounted) AppFeedback.showToast(context, 'share error: $e');
              }
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.share, size: 16, color: AppColors.sage),
                const SizedBox(width: 6),
                Text('share / save file', style: AppTypography.mono(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.sage)),
              ],
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.slateBlue,
              foregroundColor: AppColors.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: Text('done', style: AppTypography.mono(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.onPrimary)),
          ),
        ],
      ),
    );
  }

  void _restoreBackupDialog(SettingsViewModel vm) => _showRestoreDialog(vm);

  void _showRestoreDialog(SettingsViewModel vm) {
    final controller = TextEditingController();
    String? loadedFileName;
    int? loadedFileSizeBytes;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: AppColors.border, width: 1.2),
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.alertRedMuted,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.alertRed.withValues(alpha: 0.3)),
                ),
                child: Icon(Icons.settings_backup_restore, size: 20, color: AppColors.alertRed),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text('restore vault backup', style: AppTypography.headlineSmall.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.alertRedMuted.withValues(alpha: 0.25),
                    border: Border.all(color: AppColors.alertRed.withValues(alpha: 0.4)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.warning_amber_rounded, size: 18, color: AppColors.alertRed),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'restoring will overwrite current vault data with verified backup records.',
                          style: AppTypography.mono(fontSize: 12.5, color: AppColors.textPrimary, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'backup payload (json)',
                  style: AppTypography.mono(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TactilePressable(
                      onTap: () async {
                        try {
                          final files = await FilePicker.pickFiles(
                            type: FileType.custom,
                            allowedExtensions: ['json'],
                          );
                          if (files.isNotEmpty) {
                            final pickedFile = files.single;
                            String content;
                            if (pickedFile.path != null) {
                              content = await File(pickedFile.path!).readAsString();
                            } else {
                              final bytes = await pickedFile.readAsBytes();
                              content = utf8.decode(bytes);
                            }
                            if (content.trim().isNotEmpty) {
                              final fileSize = pickedFile.lengthSync() ?? content.length;
                              setDialogState(() {
                                controller.text = content.trim();
                                loadedFileName = pickedFile.name;
                                loadedFileSizeBytes = fileSize;
                              });
                              VibrationService.instance.tap();
                              if (ctx.mounted) {
                                AppFeedback.showToast(ctx, '✓ loaded: ${pickedFile.name}');
                              }
                            } else {
                              if (ctx.mounted) {
                                AppFeedback.showToast(ctx, 'selected file is empty');
                              }
                            }
                          }
                        } catch (e) {
                          if (ctx.mounted) {
                            AppFeedback.showToast(ctx, 'failed to read file: $e');
                          }
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.folder_open, size: 14, color: AppColors.slateBlue),
                            const SizedBox(width: 5),
                            Text(
                              'pick file',
                              style: AppTypography.mono(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slateBlue),
                            ),
                          ],
                        ),
                      ),
                    ),
                    TactilePressable(
                      onTap: () async {
                        final data = await Clipboard.getData('text/plain');
                        if (data?.text != null && data!.text!.trim().isNotEmpty) {
                          setDialogState(() {
                            controller.text = data.text!.trim();
                            loadedFileName = null;
                            loadedFileSizeBytes = null;
                          });
                          VibrationService.instance.tap();
                          if (ctx.mounted) {
                            AppFeedback.showToast(ctx, '✓ pasted from clipboard');
                          }
                        } else {
                          if (ctx.mounted) {
                            AppFeedback.showToast(ctx, 'clipboard is empty');
                          }
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.content_paste, size: 14, color: AppColors.sage),
                            const SizedBox(width: 5),
                            Text(
                              'paste from clipboard',
                              style: AppTypography.mono(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.sage),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (loadedFileName != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.sageMuted.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.sage.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle_outline, size: 14, color: AppColors.sage),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'loaded from: $loadedFileName${loadedFileSizeBytes != null ? ' (${_formatRestoreFileSize(loadedFileSizeBytes!)})' : ''}',
                            style: AppTypography.mono(fontSize: 11.5, color: AppColors.textPrimary),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: () {
                            setDialogState(() {
                              loadedFileName = null;
                              loadedFileSizeBytes = null;
                              controller.clear();
                            });
                          },
                          child: Icon(Icons.close, size: 14, color: AppColors.textTertiary),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: controller,
                  maxLines: 5,
                  style: AppTypography.mono(fontSize: 13, color: AppColors.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'paste exported json backup envelope here...',
                    hintStyle: AppTypography.mono(fontSize: 13, color: AppColors.textTertiary),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppColors.border)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppColors.border)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppColors.slateBlue, width: 1.5)),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                  onChanged: (text) {
                    if (loadedFileName != null && text.trim().isEmpty) {
                      setDialogState(() {
                        loadedFileName = null;
                        loadedFileSizeBytes = null;
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('cancel', style: AppTypography.mono(fontSize: 13, color: AppColors.textSecondary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.slateBlue,
                foregroundColor: AppColors.onPrimary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              ),
              onPressed: () {
                final payload = controller.text.trim();
                if (payload.isEmpty) {
                  AppFeedback.showToast(context, 'please provide backup payload');
                  return;
                }
                Navigator.pop(ctx);
                _showRestoreProgressDialog(vm, payload);
              },
              child: Text('verify & restore', style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.onPrimary)),
            ),
          ],
        ),
      ),
    );
  }

  String _formatRestoreFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    return '${(bytes / 1024).round()} KB';
  }

  void _showRestoreProgressDialog(SettingsViewModel vm, String payload) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _RestoreProgressModal(
        viewModel: vm,
        payload: payload,
        onVaultRestored: () {
          widget.onVaultRestored?.call();
        },
      ),
    );
  }

  Future<void> _exportDoctorPdf() async {
    try {
      final medRepo = MedicineRepository();
      final meds = await medRepo.getMedicines();
      final doseLogs = await medRepo.getTodayDoseLogs();
      final adherence = await medRepo.getWeeklyAdherence();
      if (!mounted) return;
      await ClinicalReportService.instance.previewOrPrintReport(
        context: context,
        medicines: meds,
        doseLogs: doseLogs,
        adherence: adherence,
        settings: widget.viewModel.settings,
      );
    } catch (e) {
      if (mounted) {
        AppFeedback.showToast(context, 'pdf export error: $e');
      }
    }
  }

  void _showBatteryOptimizationDialog(SettingsViewModel vm) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: AppColors.border, width: 1.2),
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.slateBlueMuted.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.slateBlue.withValues(alpha: 0.3)),
              ),
              child: Icon(Icons.battery_alert_outlined, size: 20, color: AppColors.slateBlueLight),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text('alarm reliability', style: AppTypography.headlineSmall.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'oem battery optimization rules:',
                style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 8),
              Text(
                'aggressive background killer operating systems (xiaomi hyperos/miui, samsung oneui, oneplus coloros) terminate timers when the screen is locked.',
                style: AppTypography.bodySmall.copyWith(fontSize: 13, height: 1.45, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  'recommended steps:\n'
                  '1. open settings > apps > jal-aushadhi\n'
                  '2. tap battery > choose "unrestricted"\n'
                  '3. enable "allow background autostart"\n'
                  '4. lock jal-aushadhi in recent apps drawer',
                  style: AppTypography.mono(fontSize: 12.5, height: 1.5, color: AppColors.textPrimary),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('close', style: AppTypography.mono(fontSize: 13, color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.slateBlue,
              foregroundColor: AppColors.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await vm.rescheduleAllAlarms();
              if (mounted) {
                AppFeedback.showToast(context, 'rescheduled all active alarms & cadence');
              }
            },
            child: Text('reschedule alarms', style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.onPrimary)),
          ),
        ],
      ),
    );
  }

  void _confirmClear(SettingsViewModel vm) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: AppColors.border, width: 1.2),
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.alertRedMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.alertRed.withValues(alpha: 0.3)),
              ),
              child: Icon(Icons.delete_forever_outlined, size: 20, color: AppColors.alertRed),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text('clear all data', style: AppTypography.headlineSmall.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        content: Text(
          'wipes all medicine prescriptions, intake logs, and restores defaults. are you sure?',
          style: AppTypography.bodySmall.copyWith(fontSize: 13.5, height: 1.45, color: AppColors.textPrimary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('cancel', style: AppTypography.mono(fontSize: 13, color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.alertRed,
              foregroundColor: AppColors.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            ),
            onPressed: () async {
              await vm.clearAllData();
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text('clear everything', style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.onPrimary)),
          ),
        ],
      ),
    );
  }

  Widget _buildAboutAndCreditsSection(SettingsViewModel vm) {
    return Container(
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
              Text('about & legal compliance', style: AppTypography.headlineSmall),
              OfflineBadge(text: 'v1.0.0 (build 1)', dotColor: AppColors.slateBlue),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'privacy-first · zero telemetry · open-source attribution',
            style: AppTypography.mono(fontSize: 11, color: AppColors.textTertiary),
          ),
          const SizedBox(height: 14),

          // 1. Open Source Credits & Licenses
          _buildLegalTile(
            icon: Icons.code,
            title: 'open source licenses & tool credits',
            subtitle: 'tribute to flutter, sqlite, local_auth, pdf, and community tools',
            onTap: () => _showLicenses(context),
          ),
          const SizedBox(height: 8),

          // 2. 100% Offline Privacy Policy
          _buildLegalTile(
            icon: Icons.shield_outlined,
            title: 'privacy policy (offline vault declaration)',
            subtitle: '100% on-device guarantee, zero tracking & store compliance',
            onTap: () => _showPrivacyPolicyDialog(),
          ),
          const SizedBox(height: 8),

          // 3. Clinical & Medical Disclaimer
          _buildLegalTile(
            icon: Icons.medical_services_outlined,
            title: 'medical & regulatory disclaimer',
            subtitle: 'non-diagnostic tool, emergency protocols, and liability scope',
            onTap: () => _showMedicalDisclaimerDialog(),
          ),
          const SizedBox(height: 8),

          // 4. Contact Developer & System Diagnostics
          _buildLegalTile(
            icon: Icons.support_agent_outlined,
            title: 'contact developer & bug report',
            subtitle: 'source repository, feedback, and one-tap diagnostics copy',
            onTap: () => _showDeveloperContactDialog(vm),
          ),
          const SizedBox(height: 8),

          // 5. Replay Onboarding Walkthrough
          _buildLegalTile(
            icon: Icons.replay_outlined,
            title: 'replay onboarding walkthrough',
            subtitle: 'review clinical setup, biometrics, routine & medicine guides',
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const OnboardingScreen(isReplay: true),
                ),
              );
              if (mounted) {
                vm.loadSettings();
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLegalTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return TactilePressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.border),
              ),
              child: Icon(icon, size: 18, color: AppColors.slateBlue),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTypography.mono(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: AppTypography.bodySmall.copyWith(fontSize: 11, color: AppColors.textSecondary)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: AppColors.textTertiary),
          ],
        ),
      ),
    );
  }

  void _showLicenses(BuildContext context) {
    showLicensePage(
      context: context,
      applicationName: 'jal aushadhi',
      applicationVersion: '1.0.0 (build 1)',
      applicationIcon: Container(
        width: 48,
        height: 48,
        margin: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Icon(Icons.shield_outlined, size: 28, color: AppColors.slateBlue),
      ),
      applicationLegalese: '© 2026 Jal-Aushadhi Contributors. Built with 100% offline-first principles. Released under MIT License.',
    );
  }

  void _showPrivacyPolicyDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: AppColors.border, width: 1.2),
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.slateBlueMuted.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.slateBlue.withValues(alpha: 0.3)),
              ),
              child: Icon(Icons.shield_outlined, size: 20, color: AppColors.slateBlueLight),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text('offline privacy policy', style: AppTypography.headlineSmall.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  OfflineBadge(text: '0 bytes uploaded', dotColor: AppColors.sage),
                  const SizedBox(width: 8),
                  OfflineBadge(text: '100% local-first', dotColor: AppColors.slateBlue),
                ],
              ),
              const SizedBox(height: 14),
              _buildPolicyParagraph(
                '1. ZERO DATA COLLECTION',
                'Jal-Aushadhi does not collect, transmit, share, or monetize any user data. 0 bytes of network traffic are generated. We operate zero cloud servers, zero analytics trackers, and zero third-party advertising SDKs.',
              ),
              _buildPolicyParagraph(
                '2. 100% ON-DEVICE STORAGE',
                'All medication prescriptions, intake logs, hydration records, and personal body metrics are stored exclusively on your device in a private SQLite database.',
              ),
              _buildPolicyParagraph(
                '3. BIOMETRIC SECURITY',
                'When Biometric Vault Lock is enabled, access is gated through your hardware Secure Enclave or Android BiometricPrompt. Your biometric credentials never leave the OS hardware layer.',
              ),
              _buildPolicyParagraph(
                '4. SOVEREIGNTY & DELETION',
                'You own your data completely. You can export a cryptographically verified (SHA-256) JSON vault backup at any time or permanently wipe all records via "Clear All Data".',
              ),
              _buildPolicyParagraph(
                '5. PERMISSIONS TRANSPARENCY',
                '• Notifications / Exact Alarms: Required strictly to trigger scheduled dose & hydration reminders on time.\n• Biometrics: Used strictly to authenticate vault access.\n• Vibration: Provides tactile haptic feedback upon logging doses.',
              ),
              _buildPolicyParagraph(
                '6. PUBLIC POLICY URL (CLOUDFLARE PAGES)',
                'Hosted for store compliance and public auditability at:\nhttps://privacy-jal-aushadhi.pages.dev',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(const ClipboardData(
                text: 'Jal-Aushadhi Privacy Policy: 100% Offline, Zero Telemetry, Pure Local SQLite Storage. No data is ever collected or transmitted. Public URL: https://privacy-jal-aushadhi.pages.dev',
              ));
              AppFeedback.showToast(context, 'privacy summary & cloudflare url copied!');
            },
            child: Text('copy url & summary', style: AppTypography.mono(fontSize: 13, color: AppColors.slateBlueLight, fontWeight: FontWeight.w600)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.slateBlue,
              foregroundColor: AppColors.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: Text('close', style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.onPrimary)),
          ),
        ],
      ),
    );
  }

  void _showMedicalDisclaimerDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: AppColors.border, width: 1.2),
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.alertRedMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.alertRed.withValues(alpha: 0.3)),
              ),
              child: Icon(Icons.medical_services_outlined, size: 20, color: AppColors.alertRed),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text('medical disclaimer', style: AppTypography.headlineSmall.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.alertRed.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.alertRed.withValues(alpha: 0.3)),
                ),
                child: Text(
                  'NOT MEDICAL ADVICE: Jal-Aushadhi is an offline adherence companion and personal logging tool. It does not provide medical diagnoses, treatment, or clinical prescriptions.',
                  style: AppTypography.mono(fontSize: 12.5, color: AppColors.alertRed, fontWeight: FontWeight.w700, height: 1.4),
                ),
              ),
              const SizedBox(height: 14),
              _buildPolicyParagraph(
                '1. CONSULT YOUR PHYSICIAN',
                'Never adjust your medication dosage, schedule, or prescription regimen without consulting a licensed physician or pharmacist. Always adhere to your doctor’s prescribed instructions.',
              ),
              _buildPolicyParagraph(
                '2. MEDICAL EMERGENCIES',
                'Do NOT use this app in medical emergencies. If you suspect an adverse reaction, drug toxicity, or life-threatening situation, call your local emergency service (112 / 911 / 999) or visit the nearest emergency room immediately.',
              ),
              _buildPolicyParagraph(
                '3. RELIABILITY & USER RESPONSIBILITY',
                'You are responsible for entering accurate dosage and timing data. While alarms utilize high-priority exact alarm scheduling, device OEM battery managers or dead batteries can delay alarms. Do not rely solely on this app for life-critical medications.',
              ),
              _buildPolicyParagraph(
                '4. LIMITATION OF LIABILITY',
                'Under no circumstances shall the developers be liable for any missed doses, medication errors, adverse health events, or damages arising from the use of this software.',
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.slateBlue,
              foregroundColor: AppColors.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: Text('i understand', style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.onPrimary)),
          ),
        ],
      ),
    );
  }

  void _showDeveloperContactDialog(SettingsViewModel vm) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: AppColors.border, width: 1.2),
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.slateBlueMuted.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.slateBlue.withValues(alpha: 0.3)),
              ),
              child: Icon(Icons.support_agent_outlined, size: 20, color: AppColors.slateBlueLight),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text('contact & support', style: AppTypography.headlineSmall.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('developer details:', style: AppTypography.mono(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Jal-Aushadhi Core Engineering Team', style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                    const SizedBox(height: 4),
                    Text('contact: adityaa.developer@gmail.com', style: AppTypography.mono(fontSize: 12.5, color: AppColors.slateBlueLight)),
                    const SizedBox(height: 3),
                    Text('github: github.com/adityaa-codes/jal-aushadhi', style: AppTypography.mono(fontSize: 12.5, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text('issue reporting:', style: AppTypography.mono(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              const SizedBox(height: 6),
              Text(
                'Found a bug or need a feature? Click below to copy a complete anonymous system diagnostics report to your clipboard to paste into an email or GitHub issue.',
                style: AppTypography.bodySmall.copyWith(fontSize: 13, height: 1.45, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              TactilePressable(
                onTap: () async {
                  final stats = await vm.getStorageStats();
                  final report = '''
### Jal-Aushadhi Diagnostics Report
- App Version: 1.0.0 (build 1)
- Environment: 100% Offline Local SQLite
- Platform Engine: Flutter 3.x / Linux / Android
- Total Records: ${stats['totalRecords']}
- Medicines Count: ${stats['medsCount']}
- Water Logs Count: ${stats['waterCount']}
- Dose Logs Count: ${stats['dosesCount']}
- Estimated Storage: ${stats['estimatedKb']} KB
- Theme Mode: ${vm.settings.themeMode}
- Biometric Lock: ${vm.settings.biometricLockEnabled ? 'Active' : 'Disabled'}
- Auto-Reschedule On Boot: ${vm.settings.autoRescheduleOnBoot ? 'Active' : 'Disabled'}
- Timestamp: ${DateTime.now().toIso8601String()}
''';
                  await Clipboard.setData(ClipboardData(text: report));
                  if (mounted) {
                    AppFeedback.showToast(context, 'diagnostic report copied to clipboard!');
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.slateBlue),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.copy, size: 16, color: AppColors.slateBlueLight),
                      const SizedBox(width: 8),
                      Text('copy diagnostic report', style: AppTypography.mono(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.slateBlueLight)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.slateBlue,
              foregroundColor: AppColors.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: Text('close', style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.onPrimary)),
          ),
        ],
      ),
    );
  }

  Widget _buildPolicyParagraph(String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTypography.mono(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 3),
          Text(body, style: AppTypography.bodySmall.copyWith(fontSize: 12.5, height: 1.45, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class _RestoreProgressModal extends StatefulWidget {
  final SettingsViewModel viewModel;
  final String payload;
  final VoidCallback onVaultRestored;

  const _RestoreProgressModal({
    required this.viewModel,
    required this.payload,
    required this.onVaultRestored,
  });

  @override
  State<_RestoreProgressModal> createState() => _RestoreProgressModalState();
}

class _RestoreProgressModalState extends State<_RestoreProgressModal> {
  double _progress = 0.05;
  String _currentStep = 'initializing restore pipeline...';
  BackupResult? _result;
  bool _isDone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _executeRestore();
    });
  }

  Future<void> _executeRestore() async {
    final res = await widget.viewModel.restoreBackup(
      widget.payload,
      onProgress: (step, prog) {
        if (mounted) {
          setState(() {
            _currentStep = step;
            _progress = prog;
          });
        }
      },
    );

    if (!mounted) return;

    if (res.success) {
      await NotificationService.instance.showVaultNotification(
        title: 'vault restored successfully',
        body: 'restored ${res.medicineCount} medicines, ${res.doseLogCount} dose logs, and ${res.waterLogCount} water logs.',
      );
      VibrationService.instance.success();
      widget.onVaultRestored();
    } else {
      await NotificationService.instance.showVaultNotification(
        title: 'vault restore failed',
        body: res.message,
      );
      VibrationService.instance.alert();
    }

    setState(() {
      _result = res;
      _isDone = true;
      _progress = res.success ? 1.0 : _progress;
      _currentStep = res.success ? 'vault restore completed' : 'restore failed';
    });
  }

  @override
  Widget build(BuildContext context) {
    final isSuccess = _result?.success ?? false;

    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: _isDone ? (isSuccess ? AppColors.sage : AppColors.alertRed) : AppColors.border,
          width: 1.2,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      title: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _isDone
                  ? (isSuccess ? AppColors.sageMuted : AppColors.alertRedMuted)
                  : AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _isDone
                    ? (isSuccess ? AppColors.sage.withValues(alpha: 0.3) : AppColors.alertRed.withValues(alpha: 0.3))
                    : AppColors.border,
              ),
            ),
            child: Icon(
              !_isDone
                  ? Icons.hourglass_top_rounded
                  : (isSuccess ? Icons.check_circle_outline : Icons.error_outline),
              size: 20,
              color: !_isDone
                  ? AppColors.slateBlueLight
                  : (isSuccess ? AppColors.sage : AppColors.alertRed),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              !_isDone
                  ? 'restoring vault...'
                  : (isSuccess ? 'restore completed' : 'restore failed'),
              style: AppTypography.headlineSmall.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: _progress,
                  minHeight: 8,
                  backgroundColor: AppColors.border,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    !_isDone
                        ? AppColors.slateBlue
                        : (isSuccess ? AppColors.sage : AppColors.alertRed),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      _currentStep,
                      style: AppTypography.mono(fontSize: 12.5, color: AppColors.textSecondary),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${(_progress * 100).toInt()}%',
                    style: AppTypography.mono(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: !_isDone
                          ? AppColors.slateBlueLight
                          : (isSuccess ? AppColors.sage : AppColors.alertRed),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    _buildStepRow('1. envelope & format verification', _progress >= 0.15),
                    const SizedBox(height: 8),
                    _buildStepRow('2. sha-256 cryptographic check', _progress >= 0.55),
                    const SizedBox(height: 8),
                    _buildStepRow('3. atomic database write', _progress >= 0.85),
                    const SizedBox(height: 8),
                    _buildStepRow('4. state reload & alarm sync', _progress >= 1.0),
                  ],
                ),
              ),
              if (_isDone && isSuccess && _result != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.sageMuted.withValues(alpha: 0.25),
                    border: Border.all(color: AppColors.sage.withValues(alpha: 0.4)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'summary of restored vault:',
                        style: AppTypography.mono(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.sage),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '• ${_result!.medicineCount} medications restored\n'
                        '• ${_result!.doseLogCount} dose log history entries restored\n'
                        '• ${_result!.waterLogCount} hydration logs restored\n'
                        '• alarms & notification triggers synchronized',
                        style: AppTypography.mono(fontSize: 12.5, height: 1.45, color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                ),
              ],
              if (_isDone && !isSuccess && _result != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.alertRedMuted.withValues(alpha: 0.25),
                    border: Border.all(color: AppColors.alertRed.withValues(alpha: 0.4)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'error: ${_result!.message}',
                    style: AppTypography.mono(fontSize: 13, color: AppColors.alertRed, height: 1.4),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (_isDone)
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isSuccess ? AppColors.sage : AppColors.alertRed,
              foregroundColor: AppColors.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            ),
            onPressed: () => Navigator.pop(context),
            child: Text(
              isSuccess ? 'done' : 'close',
              style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.onPrimary),
            ),
          ),
      ],
    );
  }

  Widget _buildStepRow(String title, bool isDone) {
    return Row(
      children: [
        Icon(
          isDone ? Icons.check_circle : Icons.radio_button_unchecked,
          size: 16,
          color: isDone ? AppColors.sage : AppColors.textTertiary,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: AppTypography.mono(
              fontSize: 12.5,
              color: isDone ? AppColors.textPrimary : AppColors.textTertiary,
              fontWeight: isDone ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }
}
