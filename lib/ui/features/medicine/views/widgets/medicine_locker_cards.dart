import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../../../core/widgets/monochrome_fill_bar.dart';
import '../../../../../domain/models/medicine.dart';

/// Displays refill warning banners with +30 quick refill triggers for active low-stock medicines.
class MedicineRefillBanners extends StatelessWidget {
  final List<Medicine> lowStockMedicines;
  final ValueChanged<Medicine> onQuickRefill;

  const MedicineRefillBanners({
    super.key,
    required this.lowStockMedicines,
    required this.onQuickRefill,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      children: lowStockMedicines.map((med) {
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: colors.alertAmberMuted,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.alertAmber.withValues(alpha: 0.5)),
          ),
          child: Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                size: 18,
                color: colors.alertAmber,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${med.name} ${med.dosage}${med.unit} · ${med.currentStock} left (${med.estimatedSupplyLabel})',
                  style: AppTypography.mono(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: colors.alertAmber,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              FocusableSurface(
                semanticLabel: 'Quick refill ${med.name} by 30',
                borderRadius: BorderRadius.circular(5),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  border: Border.all(color: colors.alertAmber),
                  borderRadius: BorderRadius.circular(5),
                ),
                onTap: () => onQuickRefill(med),
                child: Text(
                  '+30',
                  style: AppTypography.mono(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: colors.alertAmber,
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

/// Summary card showing weekly medication adherence percentage and dose outcome counts.
class MedicineComplianceCard extends StatelessWidget {
  final Map<String, dynamic> adherence;

  const MedicineComplianceCard({super.key, required this.adherence});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final int? score = adherence['score'] as int?;
    final scoreText = score != null ? '$score%' : '--';
    final taken = adherence['taken'] ?? 0;
    final snoozed = adherence['snoozed'] ?? 0;
    final skipped = adherence['skipped'] ?? 0;
    final isEmpty = score == null && taken == 0 && snoozed == 0 && skipped == 0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'compliance',
                    style: AppTypography.labelMono.copyWith(
                      color: colors.textTertiary,
                    ),
                  ),
                ),
                Text(
                  scoreText,
                  style: AppTypography.mono(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.sageLight,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isEmpty
                ? 'no adherence records in window'
                : '$taken taken · $snoozed snoozed · $skipped skipped',
            style: AppTypography.mono(
              fontSize: 12,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          MonochromeFillBar(
            progress: score != null ? (score / 100).toDouble() : 0.0,
            fillColor: colors.sage,
            height: 6,
            semanticLabel: score != null
                ? 'Medication compliance score: $score percent'
                : 'Medication compliance score: no records',
          ),
        ],
      ),
    );
  }
}

/// Educational empty-state card rendered in the Medicine Locker when zero prescriptions exist.
class MedicineEmptyLockerCard extends StatelessWidget {
  final VoidCallback onAddMedicine;

  const MedicineEmptyLockerCard({
    super.key,
    required this.onAddMedicine,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.sageMuted.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.sage.withValues(alpha: 0.4)),
                ),
                child: Icon(
                  Icons.medication_outlined,
                  size: 20,
                  color: colors.sage,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'medicine vault is empty',
                        style: AppTypography.headlineSmall.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'clinical regimen features ready to configure:',
                      style: AppTypography.mono(
                        fontSize: 11.5,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const _EducationalFeatureTile(
            icon: Icons.restaurant_outlined,
            title: 'food-synchronized reminders',
            description:
                'precision dose timing relative to meals (fasting, before, with, or after food) with gastric enzyme buffer pauses.',
          ),
          const SizedBox(height: 10),
          const _EducationalFeatureTile(
            icon: Icons.alarm_on_outlined,
            title: 'critical wake alarms',
            description:
                'system wake-locks that ring even during OS Doze mode to ensure life-critical doses are never missed.',
          ),
          const SizedBox(height: 10),
          const _EducationalFeatureTile(
            icon: Icons.inventory_2_outlined,
            title: 'auto inventory tracking',
            description:
                'automatic stock countdown per dose logged with early refill alerts before running out.',
          ),
          const SizedBox(height: 18),
          Center(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.sage,
                foregroundColor: colors.onPrimary,
                elevation: 0,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              onPressed: onAddMedicine,
              child: Text(
                '+ add medicine',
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
    );
  }
}

class _EducationalFeatureTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _EducationalFeatureTile({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 2),
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: colors.border),
            ),
            child: Icon(icon, size: 15, color: colors.sage),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.mono(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: AppTypography.mono(
                    fontSize: 11.5,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
