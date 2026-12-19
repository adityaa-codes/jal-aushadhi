import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';

/// Medicine name, physical format, numeric dosage strength, and measurement unit inputs.
class MedicineFormIdentitySection extends StatelessWidget {
  final TextEditingController nameController;
  final TextEditingController dosageController;
  final FocusNode nameFocusNode;
  final FocusNode dosageFocusNode;
  final FocusNode nextFocusNode;
  final String? nameError;
  final String? dosageError;
  final String format;
  final String unit;
  final ValueChanged<String> onNameChanged;
  final ValueChanged<String> onDosageChanged;
  final ValueChanged<String> onFormatChanged;
  final ValueChanged<String> onUnitChanged;

  const MedicineFormIdentitySection({
    super.key,
    required this.nameController,
    required this.dosageController,
    required this.nameFocusNode,
    required this.dosageFocusNode,
    required this.nextFocusNode,
    required this.nameError,
    required this.dosageError,
    required this.format,
    required this.unit,
    required this.onNameChanged,
    required this.onDosageChanged,
    required this.onFormatChanged,
    required this.onUnitChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'name & format',
          style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: nameController,
          focusNode: nameFocusNode,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) => dosageFocusNode.requestFocus(),
          onChanged: onNameChanged,
          style: AppTypography.mono(fontSize: 14, color: colors.textPrimary),
          decoration: InputDecoration(
            labelText: 'medicine name',
            hintText: 'e.g. metformin',
            errorText: nameError,
            errorStyle: AppTypography.mono(fontSize: 11, color: colors.alertRed),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: ['pill', 'capsule', 'drops', 'syrup'].map((f) {
            return CompactChip(
              label: f,
              isSelected: format == f,
              selectedColor: colors.sage,
              onTap: () => onFormatChanged(f),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        Text(
          'dosage & strength',
          style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            final stackDosage =
                MediaQuery.textScalerOf(context).scale(1.0) > 1.35 ||
                constraints.maxWidth < 300;
            final dosageField = TextField(
              controller: dosageController,
              focusNode: dosageFocusNode,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => nextFocusNode.requestFocus(),
              onChanged: onDosageChanged,
              style: AppTypography.mono(fontSize: 14, color: colors.textPrimary),
              decoration: InputDecoration(
                labelText: 'strength',
                hintText: '500',
                errorText: dosageError,
                errorStyle: AppTypography.mono(
                  fontSize: 10.5,
                  color: colors.alertRed,
                ),
              ),
            );
            final unitChips = Wrap(
              spacing: 6,
              runSpacing: 6,
              children: ['mg', 'mcg', 'ml', 'iu', 'tabs'].map((u) {
                return CompactChip(
                  label: u,
                  isSelected: unit.toLowerCase() == u,
                  selectedColor: colors.sage,
                  onTap: () => onUnitChanged(u),
                );
              }).toList(),
            );
            if (stackDosage) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [dosageField, const SizedBox(height: 8), unitChips],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 110, child: dosageField),
                const SizedBox(width: 8),
                Expanded(child: unitChips),
              ],
            );
          },
        ),
      ],
    );
  }
}
