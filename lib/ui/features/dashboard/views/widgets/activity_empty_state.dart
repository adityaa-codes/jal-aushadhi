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
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colors.surfaceElevated,
              shape: BoxShape.circle,
              border: Border.all(color: colors.border),
            ),
            child: Icon(Icons.history_toggle_off, size: 22, color: colors.textTertiary),
          ),
          const SizedBox(height: 12),
          Text(
            'no intake entries found',
            style: AppTypography.mono(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            hasActiveFilters
                ? 'no logs match the active filter criteria'
                : 'no intake recorded for $selectedRange',
            style: AppTypography.sans(fontSize: 12.5, color: colors.textSecondary),
            textAlign: TextAlign.center,
          ),
          if (hasActiveFilters) ...[
            const SizedBox(height: 14),
            Tooltip(
              message: 'Reset all active filters',
              excludeFromSemantics: true,
              child: TactilePressable(
                semanticLabel: 'Reset all active filters',
                onTap: onResetFilters,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: colors.border),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'reset all filters',
                    style: AppTypography.mono(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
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
