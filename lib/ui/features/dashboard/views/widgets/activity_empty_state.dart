import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/tactile_pressable.dart';

/// Empty state card shown when no timeline entries match the active range or filters.
class ActivityEmptyState extends StatelessWidget {
  final bool hasActiveFilters;
  final String selectedRange;
  final VoidCallback onResetFilters;

  const ActivityEmptyState({
    super.key,
    required this.hasActiveFilters,
    required this.selectedRange,
    required this.onResetFilters,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: colors.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.history_toggle_off_rounded, size: 22, color: colors.textTertiary),
          ),
          const SizedBox(height: 12),
          Text(
            'no entries yet',
            style: AppTypography.headlineSmall.copyWith(
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            hasActiveFilters
                ? 'no logs match the active filters'
                : 'nothing logged for $selectedRange yet',
            style: AppTypography.sans(fontSize: 12.5, color: colors.textSecondary),
            textAlign: TextAlign.center,
          ),
          if (hasActiveFilters) ...[
            const SizedBox(height: 14),
            TactilePressable(
              semanticLabel: 'Reset all active filters',
              onTap: onResetFilters,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'reset filters',
                  style: AppTypography.sans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
