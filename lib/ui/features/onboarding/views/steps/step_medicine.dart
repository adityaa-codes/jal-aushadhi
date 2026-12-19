import 'package:material_ui/material_ui.dart';
import '../../../../core/widgets/focusable_surface.dart';
import 'package:uuid/uuid.dart';
import '../../../../../domain/models/medicine.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/tactile_pressable.dart';
import '../../view_models/onboarding_view_model.dart';
import 'onboarding_custom_medicine_form.dart';
import 'onboarding_medicine_cards.dart';

/// Step 4: Clinical locker capability overview and optional first medicine staging.
class OnboardingStepMedicine extends StatelessWidget {
  static const Uuid _uuid = Uuid();

  final OnboardingViewModel viewModel;

  const OnboardingStepMedicine({
    super.key,
    required this.viewModel,
  });

  Medicine _buildVitaminD3Preset() {
    return Medicine(
      id: _uuid.v4(),
      name: 'vitamin d3',
      dosage: '1000',
      unit: 'iu',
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
    final isCustomExpanded = viewModel.isCustomMedicineExpanded;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        Semantics(
          header: true,
          child: Text(
            'guided first medicine & showcase',
            style: AppTypography.headlineMedium.copyWith(
              color: colors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'learn core clinical locker capabilities or stage your first active prescription.',
          style: AppTypography.bodySmall.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: 16),
        const OnboardingMedicineShowcaseCard(),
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
        OnboardingMedicinePresetCard(
          title: 'Daily Vitamin D3',
          subtitle: '1000 iu · Morning · With Breakfast',
          tag: 'supplement',
          tagColor: colors.sage,
          isSelected: viewModel.firstMedicine?.name == 'vitamin d3',
          onTap: () => viewModel.selectPresetMedicine(_buildVitaminD3Preset()),
        ),
        const SizedBox(height: 8),
        OnboardingMedicinePresetCard(
          title: 'Metformin',
          subtitle: '500 mg · Daily · After Meals',
          tag: 'rx · critical',
          tagColor: colors.alertRed,
          isSelected: viewModel.firstMedicine?.name == 'metformin',
          onTap: () => viewModel.selectPresetMedicine(_buildMetforminPreset()),
        ),
        const SizedBox(height: 8),
        OnboardingMedicinePresetCard(
          title: 'Thyroxine',
          subtitle: '50 mcg · Fasting · 30m Before Breakfast',
          tag: 'rx · fasting',
          tagColor: colors.alertAmber,
          isSelected: viewModel.firstMedicine?.name == 'thyroxine',
          onTap: () => viewModel.selectPresetMedicine(_buildThyroxinePreset()),
        ),
        const SizedBox(height: 8),
        Semantics(
          expanded: isCustomExpanded,
          child: FocusableSurface(
            semanticLabel:
                '${isCustomExpanded ? "Collapse" : "Expand"} custom medicine configuration',
            shrinkWrap: false,
            onTap: viewModel.toggleCustomMedicineExpanded,
            borderRadius: BorderRadius.circular(6),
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
                  isCustomExpanded
                      ? Icons.remove_circle_outline
                      : Icons.add_circle_outline,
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
                  isCustomExpanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  size: 18,
                  color: colors.textSecondary,
                ),
              ],
            ),
          ),
        ),
        if (isCustomExpanded) ...[
          const SizedBox(height: 10),
          OnboardingCustomMedicineForm(viewModel: viewModel),
        ],
        const SizedBox(height: 16),
        _buildStagedBanner(colors),
        const SizedBox(height: 10),
        Center(
          child: TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => viewModel.setFirstMedicine(null),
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

  Widget _buildStagedBanner(AppColorTokens colors) {
    final med = viewModel.firstMedicine;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: med != null
            ? colors.sage.withValues(alpha: 0.1)
            : colors.surfaceElevated,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: med != null ? colors.sage : colors.border,
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Icon(
            med != null ? Icons.medication : Icons.info_outline,
            size: 20,
            color: med != null ? colors.sage : colors.textTertiary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: med != null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'staged: ${med.name} (${med.dosage}${med.unit})',
                        style: AppTypography.mono(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        'time: ${med.scheduledTime} · ${med.foodTiming} · stock: ${med.currentStock}',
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
          if (med != null)
            TactilePressable(
              semanticLabel: 'Clear staged medicine',
              onTap: () => viewModel.setFirstMedicine(null),
              child: Container(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: colors.border),
                ),
                child: Text(
                  'clear',
                  style: AppTypography.mono(
                    fontSize: 10.5,
                    color: colors.alertRed,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
