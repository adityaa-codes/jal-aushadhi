import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../../../../domain/models/medicine.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';
import '../../../../core/widgets/compact_switch.dart';
import '../../../../core/widgets/stepper_control.dart';
import '../../../../core/widgets/tactile_pressable.dart';
import '../../../../core/widgets/themed_time_picker.dart';
import '../../view_models/onboarding_view_model.dart';

/// Step 4: Clinical locker capability overview and optional first medicine staging.
class OnboardingStepMedicine extends StatelessWidget {
  static const Uuid _uuid = Uuid();

  final OnboardingViewModel viewModel;
  final bool isCustomExpanded;
  final TextEditingController customNameController;
  final TextEditingController customDosageController;
  final String customUnit;
  final String customFormat;
  final String customScheduledTime;
  final String customFoodTiming;
  final int customStock;
  final bool customIsCritical;
  final VoidCallback onToggleCustomExpanded;
  final ValueChanged<Medicine> onSelectPreset;
  final VoidCallback onClearStaged;
  final VoidCallback onCustomChanged;
  final ValueChanged<String> onUnitChanged;
  final ValueChanged<String> onFormatChanged;
  final ValueChanged<String> onFoodTimingChanged;
  final ValueChanged<String> onScheduledTimeChanged;
  final ValueChanged<int> onStockChanged;
  final ValueChanged<bool> onCriticalChanged;

  const OnboardingStepMedicine({
    super.key,
    required this.viewModel,
    required this.isCustomExpanded,
    required this.customNameController,
    required this.customDosageController,
    required this.customUnit,
    required this.customFormat,
    required this.customScheduledTime,
    required this.customFoodTiming,
    required this.customStock,
    required this.customIsCritical,
    required this.onToggleCustomExpanded,
    required this.onSelectPreset,
    required this.onClearStaged,
    required this.onCustomChanged,
    required this.onUnitChanged,
    required this.onFormatChanged,
    required this.onFoodTimingChanged,
    required this.onScheduledTimeChanged,
    required this.onStockChanged,
    required this.onCriticalChanged,
  });

  Medicine _buildVitaminD3Preset() {
    return Medicine(
      id: _uuid.v4(),
      name: 'vitamin d3',
      dosage: '1000',
      unit: 'IU',
      format: 'capsule',
      scheduledTime: viewModel.settings.breakfastTime,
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
      id: _uuid.v4(),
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
      id: _uuid.v4(),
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

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        Semantics(
          header: true,
          child: Text(
            'guided first medicine & showcase',
            style: AppTypography.headlineMedium.copyWith(color: colors.textPrimary),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'learn core clinical locker capabilities or stage your first active prescription.',
          style: AppTypography.bodySmall.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'locker capabilities showcase',
                style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
              ),
              const SizedBox(height: 12),
              _ShowcaseTile(
                icon: Icons.restaurant_outlined,
                accentColor: colors.sage,
                title: '1. meal-correlated timing',
                description:
                    'intelligently synchronizes medication alerts before food (fasting), with meal, or post-meal according to your circadian schedule.',
              ),
              const SizedBox(height: 10),
              _ShowcaseTile(
                icon: Icons.warning_amber_rounded,
                accentColor: colors.alertRed,
                title: '2. critical alarm bypass',
                description:
                    'life-essential medications ring high-priority wake-locks even during silent mode and deep Android Doze mode.',
              ),
              const SizedBox(height: 10),
              _ShowcaseTile(
                icon: Icons.inventory_2_outlined,
                accentColor: colors.slateBlue,
                title: '3. auto inventory & refill warnings',
                description:
                    'automatically decrements pill stocks upon dose verification and sounds warnings when less than 7 days remain.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '1-tap quick starters',
          style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
        ),
        const SizedBox(height: 4),
        Text(
          'choose a common starter prescription preset, customize one, or skip to enter with an empty locker',
          style: AppTypography.bodySmall.copyWith(
            fontSize: 12,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 10),
        _MedicinePresetCard(
          title: 'Daily Vitamin D3',
          subtitle: '1000 IU · Morning · With Breakfast',
          tag: 'supplement',
          tagColor: colors.sage,
          isSelected: viewModel.firstMedicine?.name == 'vitamin d3',
          onTap: () => onSelectPreset(_buildVitaminD3Preset()),
        ),
        const SizedBox(height: 8),
        _MedicinePresetCard(
          title: 'Metformin',
          subtitle: '500 mg · Daily · After Meals',
          tag: 'rx · critical',
          tagColor: colors.alertRed,
          isSelected: viewModel.firstMedicine?.name == 'metformin',
          onTap: () => onSelectPreset(_buildMetforminPreset()),
        ),
        const SizedBox(height: 8),
        _MedicinePresetCard(
          title: 'Thyroxine',
          subtitle: '50 mcg · Fasting · 30m Before Breakfast',
          tag: 'rx · fasting',
          tagColor: colors.alertAmber,
          isSelected: viewModel.firstMedicine?.name == 'thyroxine',
          onTap: () => onSelectPreset(_buildThyroxinePreset()),
        ),
        const SizedBox(height: 8),
        Semantics(
          expanded: isCustomExpanded,
          child: TactilePressable(
            semanticLabel:
                '${isCustomExpanded ? "Collapse" : "Expand"} custom medicine configuration',
            onTap: onToggleCustomExpanded,
            scaleFactor: 0.98,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isCustomExpanded ? colors.surfaceElevated : colors.surface,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: isCustomExpanded ? colors.slateBlue : colors.border,
                  width: isCustomExpanded ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isCustomExpanded ? Icons.remove_circle_outline : Icons.add_circle_outline,
                    size: 18,
                    color: colors.slateBlue,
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
                            color: colors.textPrimary,
                          ),
                        ),
                        Text(
                          'input your exact personal medication name, dosage & food correlation',
                          style: AppTypography.sans(
                            fontSize: 11.5,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    isCustomExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                    size: 18,
                    color: colors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (isCustomExpanded) ...[
          const SizedBox(height: 10),
          _buildCustomMedicineForm(context, colors),
        ],
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: viewModel.firstMedicine != null
                ? colors.sage.withValues(alpha: 0.1)
                : colors.surfaceElevated,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: viewModel.firstMedicine != null ? colors.sage : colors.border,
              width: 1.2,
            ),
          ),
          child: Row(
            children: [
              Icon(
                viewModel.firstMedicine != null ? Icons.medication : Icons.info_outline,
                size: 20,
                color: viewModel.firstMedicine != null ? colors.sage : colors.textTertiary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: viewModel.firstMedicine != null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'staged: ${viewModel.firstMedicine!.name} (${viewModel.firstMedicine!.dosage}${viewModel.firstMedicine!.unit})',
                            style: AppTypography.mono(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                          Text(
                            'time: ${viewModel.firstMedicine!.scheduledTime} · ${viewModel.firstMedicine!.foodTiming} · stock: ${viewModel.firstMedicine!.currentStock}',
                            style: AppTypography.mono(
                              fontSize: 11,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      )
                    : Text(
                        'no medicine staged (will initialize with clean empty locker)',
                        style: AppTypography.mono(
                          fontSize: 11.5,
                          color: colors.textSecondary,
                        ),
                      ),
              ),
              if (viewModel.firstMedicine != null)
                TactilePressable(
                  semanticLabel: 'Clear staged medicine',
                  onTap: onClearStaged,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: colors.border),
                    ),
                    child: Text(
                      'clear',
                      style: AppTypography.mono(fontSize: 10.5, color: colors.alertRed),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: TextButton(
            onPressed: onClearStaged,
            child: Text(
              'skip for now (continue with clean empty locker)',
              style: AppTypography.mono(
                fontSize: 11.5,
                color: colors.textSecondary,
                letterSpacing: -0.1,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildCustomMedicineForm(BuildContext context, AppColorTokens colors) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.slateBlue),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'custom prescription configuration',
            style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
          ),
          const SizedBox(height: 10),
          Builder(
            builder: (context) {
              final stackFields = MediaQuery.textScalerOf(context).scale(1.0) > 1.35;
              final nameField = TextFormField(
                controller: customNameController,
                style: AppTypography.mono(fontSize: 13, color: colors.textPrimary),
                decoration: InputDecoration(
                  labelText: 'medicine name',
                  labelStyle: AppTypography.mono(fontSize: 11, color: colors.textSecondary),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  border: OutlineInputBorder(borderSide: BorderSide(color: colors.border)),
                ),
                onChanged: (_) => onCustomChanged(),
              );
              final dosageField = TextFormField(
                controller: customDosageController,
                style: AppTypography.mono(fontSize: 13, color: colors.textPrimary),
                decoration: InputDecoration(
                  labelText: 'dosage',
                  labelStyle: AppTypography.mono(fontSize: 11, color: colors.textSecondary),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  border: OutlineInputBorder(borderSide: BorderSide(color: colors.border)),
                ),
                onChanged: (_) => onCustomChanged(),
              );
              if (stackFields) {
                return Column(
                  children: [nameField, const SizedBox(height: 8), dosageField],
                );
              }
              return Row(
                children: [
                  Expanded(flex: 2, child: nameField),
                  const SizedBox(width: 8),
                  Expanded(flex: 1, child: dosageField),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Text(
            'dosage unit:',
            style: AppTypography.mono(fontSize: 11, color: colors.textSecondary),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ['mg', 'mcg', 'ml', 'IU', 'pill'].map((u) {
              return CompactChip(
                label: u,
                isSelected: customUnit == u,
                selectedColor: colors.slateBlue,
                onTap: () => onUnitChanged(u),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Text(
            'medicine format:',
            style: AppTypography.mono(fontSize: 11, color: colors.textSecondary),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ['pill', 'capsule', 'drops', 'syrup'].map((f) {
              return CompactChip(
                label: f,
                isSelected: customFormat == f,
                selectedColor: colors.slateBlue,
                onTap: () => onFormatChanged(f),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Text(
            'food correlation:',
            style: AppTypography.mono(fontSize: 11, color: colors.textSecondary),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ['before food', 'with meal', 'after food', 'anytime'].map((t) {
              return CompactChip(
                label: t,
                isSelected: customFoodTiming == t,
                selectedColor: colors.slateBlue,
                onTap: () => onFoodTimingChanged(t),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Builder(
            builder: (context) {
              final stackSchedule = MediaQuery.textScalerOf(context).scale(1.0) > 1.35;
              final timeCard = TactilePressable(
                semanticLabel: 'Scheduled time: $customScheduledTime. Tap to edit',
                onTap: () => showThemedTimePicker(
                  context,
                  currentHhMm: customScheduledTime,
                  onSelected: onScheduledTimeChanged,
                ),
                scaleFactor: 0.96,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: colors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'scheduled time',
                        style: AppTypography.mono(fontSize: 10.5, color: colors.textSecondary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        customScheduledTime,
                        style: AppTypography.mono(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
              final stockColumn = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'stock count',
                    style: AppTypography.mono(fontSize: 10.5, color: colors.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  StepperControl(
                    itemLabel: 'stock count',
                    valueText: '$customStock units',
                    accentColor: colors.slateBlue,
                    onDecrement: () => onStockChanged((customStock - 5).clamp(5, 500)),
                    onIncrement: () => onStockChanged((customStock + 5).clamp(5, 500)),
                  ),
                ],
              );
              if (stackSchedule) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [timeCard, const SizedBox(height: 10), stockColumn],
                );
              }
              return Row(
                children: [
                  Expanded(child: timeCard),
                  const SizedBox(width: 10),
                  Expanded(child: stockColumn),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'critical life-essential medicine (wake-lock alert)',
                  style: AppTypography.mono(fontSize: 11, color: colors.textSecondary),
                ),
              ),
              const SizedBox(width: 8),
              CompactSwitch(
                semanticLabel: 'critical life-essential medicine',
                value: customIsCritical,
                activeThumbColor: colors.alertRed,
                onChanged: onCriticalChanged,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ShowcaseTile extends StatelessWidget {
  final IconData icon;
  final Color accentColor;
  final String title;
  final String description;

  const _ShowcaseTile({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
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
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: AppTypography.sans(
                  fontSize: 11.5,
                  color: colors.textSecondary,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MedicinePresetCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String tag;
  final Color tagColor;
  final bool isSelected;
  final VoidCallback onTap;

  const _MedicinePresetCard({
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.tagColor,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final Color tagMutedBg = tagColor == colors.alertRed
        ? colors.alertRedMuted
        : (tagColor == colors.alertAmber ? colors.alertAmberMuted : colors.sageMuted);
    return Semantics(
      selected: isSelected,
      child: TactilePressable(
        semanticLabel: '$title, $tag, $subtitle',
        onTap: onTap,
        scaleFactor: 0.98,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isSelected ? colors.surfaceElevated : colors.surface,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: isSelected ? tagColor : colors.border,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                isSelected ? Icons.check_circle : Icons.radio_button_off,
                size: 18,
                color: isSelected ? tagColor : colors.textTertiary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          title.toLowerCase(),
                          style: AppTypography.mono(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: tagMutedBg,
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
                      style: AppTypography.sans(
                        fontSize: 11.5,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
