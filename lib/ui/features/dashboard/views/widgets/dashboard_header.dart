import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../view_models/dashboard_view_model.dart';

/// Top header bar for Dashboard showing app title, formatted date, and theme toggle.
class DashboardHeader extends StatelessWidget {
  final String dateString;
  final DashboardViewModel viewModel;

  const DashboardHeader({
    super.key,
    required this.dateString,
    required this.viewModel,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = AppColors.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'jal aushadhi',
                  style: AppTypography.headlineLarge.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                dateString,
                style: AppTypography.mono(
                  fontSize: 12.5,
                  color: colors.textSecondary,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: isDark ? 'Switch to light mode' : 'Switch to dark mode',
          excludeFromSemantics: true,
          child: FocusableSurface(
            semanticLabel: isDark ? 'Switch to light mode' : 'Switch to dark mode',
            borderRadius: BorderRadius.circular(6),
            onTap: () {
              viewModel.playSelectionHaptic();
              viewModel.toggleTheme(isCurrentlyDark: isDark);
            },
            decoration: BoxDecoration(
              color: colors.surfaceElevated,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: colors.border),
            ),
            child: AnimatedContainer(
              duration: disableAnimations
                  ? Duration.zero
                  : const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 6,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedRotation(
                    turns: isDark ? 0.0 : 0.5,
                    duration: disableAnimations
                        ? Duration.zero
                        : const Duration(milliseconds: 320),
                    curve: Curves.easeInOutCubic,
                    child: AnimatedSwitcher(
                      duration: disableAnimations
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      transitionBuilder: (child, animation) {
                        return ScaleTransition(
                          scale: animation,
                          child: FadeTransition(
                            opacity: animation,
                            child: child,
                          ),
                        );
                      },
                      child: Icon(
                        isDark
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
                        key: ValueKey<bool>(isDark),
                        size: 13,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  AnimatedSwitcher(
                    duration: disableAnimations
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    child: Text(
                      isDark ? 'white' : 'dark',
                      key: ValueKey<bool>(isDark),
                      style: AppTypography.mono(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
