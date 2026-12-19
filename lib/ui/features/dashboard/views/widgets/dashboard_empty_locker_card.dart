import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/focusable_surface.dart';

/// Compact warning banner linking to the Medication Locker when active prescriptions run low.
class DashboardLowStockBanner extends StatelessWidget {
  final String medicineName;
  final int currentStock;
  final String supplyLabel;
  final int extraCount;
  final VoidCallback onOpenLocker;

  const DashboardLowStockBanner({
    super.key,
    required this.medicineName,
    required this.currentStock,
    required this.supplyLabel,
    required this.extraCount,
    required this.onOpenLocker,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final extraText = extraCount > 0 ? ' +$extraCount more' : '';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: colors.alertAmberMuted,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.alertAmber.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, size: 16, color: colors.alertAmber),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'refill needed: $medicineName ($currentStock left · $supplyLabel)$extraText',
              style: AppTypography.mono(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.alertAmber,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          FocusableSurface(
            semanticLabel: 'Open medicine locker',
            borderRadius: BorderRadius.circular(4),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            onTap: onOpenLocker,
            child: Text(
              'locker →',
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
  }
}

/// Welcoming onboarding/empty card shown on Dashboard when zero medicines exist in the vault.
class DashboardEmptyLockerCard extends StatelessWidget {
  final VoidCallback onAddFirstMedicine;

  const DashboardEmptyLockerCard({
    super.key,
    required this.onAddFirstMedicine,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colors.sageMuted.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colors.sage.withValues(alpha: 0.4)),
            ),
            child: Icon(Icons.medication_outlined, size: 22, color: colors.sage),
          ),
          const SizedBox(height: 12),
          Semantics(
            header: true,
            child: Text(
              'locker is empty',
              style: AppTypography.headlineSmall.copyWith(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'configure meal-correlated reminders, wake alarms & inventory tracking for your prescriptions.',
            style: AppTypography.mono(fontSize: 12, color: colors.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.sage,
              foregroundColor: colors.onPrimary,
              elevation: 0,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            onPressed: onAddFirstMedicine,
            child: Text(
              '[+] add your first medicine to locker',
              style: AppTypography.mono(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: colors.onPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
