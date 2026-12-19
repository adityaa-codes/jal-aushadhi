import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'tactile_pressable.dart';

/// 3-way accessible medication action control (taken, snooze, skip).
class DoseToggleGroup extends StatelessWidget {
  final String? currentAction;
  final ValueChanged<String> onToggle;
  final String? medicineName;

  const DoseToggleGroup({
    super.key,
    required this.currentAction,
    required this.onToggle,
    this.medicineName,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final active = currentAction?.toLowerCase();
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final stackOrWrap = textScale > 1.45 || constraints.maxWidth < 290;
        final takenBtn = _buildSegment(
          context,
          label: 'taken',
          icon: active == 'taken' ? Icons.check : null,
          isSelected: active == 'taken',
          activeBg: colors.sage,
          activeFg: colors.onPrimary,
          inactiveBg: colors.surfaceElevated,
          inactiveBorder: colors.border,
          inactiveFg: colors.textPrimary,
          onTap: () => onToggle('taken'),
        );
        final snoozeBtn = _buildSegment(
          context,
          label: 'snooze',
          icon: active == 'snooze' ? Icons.snooze : null,
          isSelected: active == 'snooze',
          activeBg: colors.alertAmber,
          activeFg: colors.onPrimary,
          inactiveBg: colors.surfaceElevated,
          inactiveBorder: colors.border,
          inactiveFg: colors.textSecondary,
          onTap: () => onToggle('snooze'),
        );
        final skipBtn = _buildSegment(
          context,
          label: 'skip',
          icon: active == 'skip' ? Icons.close : null,
          isSelected: active == 'skip',
          activeBg: colors.borderFocused,
          activeFg: colors.onPrimary,
          inactiveBg: colors.surfaceElevated,
          inactiveBorder: colors.border,
          inactiveFg: colors.textSecondary,
          onTap: () => onToggle('skip'),
        );

        if (stackOrWrap) {
          return Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [takenBtn, snoozeBtn, skipBtn],
          );
        }

        return Row(
          children: [
            Expanded(flex: 4, child: takenBtn),
            const SizedBox(width: 6),
            Expanded(flex: 3, child: snoozeBtn),
            const SizedBox(width: 6),
            Expanded(flex: 3, child: skipBtn),
          ],
        );
      },
    );
  }

  Widget _buildSegment(
    BuildContext context, {
    required String label,
    required IconData? icon,
    required bool isSelected,
    required Color activeBg,
    required Color activeFg,
    required Color inactiveBg,
    required Color inactiveBorder,
    required Color inactiveFg,
    required VoidCallback onTap,
  }) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final actionVerb = label == 'taken'
        ? 'Mark'
        : (label == 'snooze' ? 'Snooze' : 'Skip');
    final semanticLabel = medicineName != null && medicineName!.isNotEmpty
        ? '$actionVerb $medicineName${label == 'taken' ? ' as taken' : ''}'
        : label;

    return Semantics(
      selected: isSelected,
      child: TactilePressable(
        onTap: onTap,
        scaleFactor: 0.94,
        semanticLabel: semanticLabel,
        child: AnimatedContainer(
          duration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 140),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          decoration: BoxDecoration(
            color: isSelected ? activeBg : inactiveBg,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: isSelected ? activeBg : inactiveBorder,
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 12, color: activeFg),
                const SizedBox(width: 3),
              ],
              Flexible(
                child: Text(
                  label,
                  style: AppTypography.mono(
                    fontSize: 11.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? activeFg : inactiveFg,
                  ),
                  maxLines: textScale > 1.35 ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
