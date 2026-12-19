import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';
import '../../../../core/widgets/compact_switch.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../../../core/widgets/stepper_control.dart';
import '../../../../core/widgets/themed_time_picker.dart';
import '../../view_models/onboarding_view_model.dart';

/// Custom prescription configuration form inside Onboarding Step 4 backed by [OnboardingViewModel].
class OnboardingCustomMedicineForm extends StatefulWidget {
  final OnboardingViewModel viewModel;

  const OnboardingCustomMedicineForm({super.key, required this.viewModel});

  @override
  State<OnboardingCustomMedicineForm> createState() =>
      _OnboardingCustomMedicineFormState();
}

class _OnboardingCustomMedicineFormState
    extends State<OnboardingCustomMedicineForm> {
  late final TextEditingController _nameController;
  late final TextEditingController _dosageController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.viewModel.customMedicineName,
    );
    _dosageController = TextEditingController(
      text: widget.viewModel.customDosage,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final colors = AppColors.of(context);
    final stackFields = MediaQuery.textScalerOf(context).scale(1.0) > 1.35;

    final nameField = TextFormField(
      controller: _nameController,
      style: AppTypography.mono(fontSize: 13, color: colors.textPrimary),
      decoration: InputDecoration(
        labelText: 'medicine name',
        labelStyle: AppTypography.mono(
          fontSize: 11,
          color: colors.textSecondary,
        ),
        errorText: vm.customNameError,
        errorStyle: AppTypography.mono(fontSize: 10.5, color: colors.alertRed),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
        ),
        border: OutlineInputBorder(borderSide: BorderSide(color: colors.border)),
      ),
      onChanged: (val) => vm.updateCustomMedicineFields(name: val),
    );

    final dosageField = TextFormField(
      controller: _dosageController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: AppTypography.mono(fontSize: 13, color: colors.textPrimary),
      decoration: InputDecoration(
        labelText: 'dosage',
        labelStyle: AppTypography.mono(
          fontSize: 11,
          color: colors.textSecondary,
        ),
        errorText: vm.customDosageError,
        errorStyle: AppTypography.mono(fontSize: 10.5, color: colors.alertRed),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
        ),
        border: OutlineInputBorder(borderSide: BorderSide(color: colors.border)),
      ),
      onChanged: (val) => vm.updateCustomMedicineFields(dosage: val),
    );

    final timeCard = FocusableSurface(
      semanticLabel:
          'Scheduled time: ${vm.customScheduledTime}. Tap to edit',
      shrinkWrap: false,
      borderRadius: BorderRadius.circular(6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.border),
      ),
      onTap: () => showThemedTimePicker(
        context,
        currentHhMm: vm.customScheduledTime,
        onSelected: (time) =>
            vm.updateCustomMedicineFields(scheduledTime: time),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'scheduled time',
            style: AppTypography.mono(
              fontSize: 10.5,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            vm.customScheduledTime,
            style: AppTypography.mono(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
        ],
      ),
    );

    final stockColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'stock count',
          style: AppTypography.mono(
            fontSize: 10.5,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        StepperControl(
          itemLabel: 'stock count',
          valueText: '${vm.customStock} units',
          accentColor: colors.slateBlue,
          onDecrement: vm.customStock > 1
              ? () => vm.updateCustomMedicineFields(
                    stock: (vm.customStock - 5).clamp(1, 365),
                  )
              : null,
          onIncrement: vm.customStock < 365
              ? () => vm.updateCustomMedicineFields(
                    stock: (vm.customStock + 5).clamp(1, 365),
                  )
              : null,
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final stackResponsive = stackFields || constraints.maxWidth < 340;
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
              Semantics(
                header: true,
                child: Text(
                  'custom prescription configuration',
                  style: AppTypography.labelMono.copyWith(
                    color: colors.textTertiary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (stackResponsive)
                Column(
                  children: [nameField, const SizedBox(height: 8), dosageField],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: nameField),
                    const SizedBox(width: 8),
                    Expanded(flex: 1, child: dosageField),
                  ],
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
            children: OnboardingViewModel.customUnitOptions.map((u) {
              return CompactChip(
                label: u,
                isSelected: vm.customUnit == u,
                selectedColor: colors.slateBlue,
                onTap: () => vm.updateCustomMedicineFields(unit: u),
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
            children: OnboardingViewModel.customFormatOptions.map((f) {
              return CompactChip(
                label: f,
                isSelected: vm.customFormat == f,
                selectedColor: colors.slateBlue,
                onTap: () => vm.updateCustomMedicineFields(format: f),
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
            children: OnboardingViewModel.customFoodTimingOptions.map((t) {
              return CompactChip(
                label: t,
                isSelected: vm.customFoodTiming == t,
                selectedColor: colors.slateBlue,
                onTap: () => vm.updateCustomMedicineFields(foodTiming: t),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          if (stackResponsive)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [timeCard, const SizedBox(height: 10), stockColumn],
            )
          else
            Row(
              children: [
                Expanded(child: timeCard),
                const SizedBox(width: 10),
                Expanded(child: stockColumn),
              ],
            ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Text(
                  'refill alert threshold (when ${vm.customRefillThreshold} units remain)',
                  style: AppTypography.mono(
                    fontSize: 11,
                    color: colors.textSecondary,
                  ),
                ),
                StepperControl(
                  itemLabel: 'refill alert threshold',
                  valueText: '${vm.customRefillThreshold} units',
                  accentColor: colors.alertAmber,
                  onDecrement: vm.customRefillThreshold > 1
                      ? () => vm.updateCustomMedicineFields(
                            refillThreshold: vm.customRefillThreshold - 1,
                          )
                      : null,
                  onIncrement: vm.customRefillThreshold < vm.customStock
                      ? () => vm.updateCustomMedicineFields(
                            refillThreshold: vm.customRefillThreshold + 1,
                          )
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          MergeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'critical life-essential medicine (wake-lock alert)',
                    style: AppTypography.mono(
                      fontSize: 11,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                CompactSwitch(
                  semanticLabel: 'critical life-essential medicine',
                  value: vm.customIsCritical,
                  activeThumbColor: colors.alertRed,
                  onChanged: (val) =>
                      vm.updateCustomMedicineFields(isCritical: val),
                ),
              ],
            ),
          ),
        ],
      ),
    );
      },
    );
  }
}
