import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/icon_tile_badge.dart';

/// Shared borderless tonal dialog chrome with icon badge, scrollable body, and minimum-48dp actions.
class ClinicalDialogScaffold extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBackgroundColor;
  final String title;
  final Widget content;
  final List<Widget> actions;
  final Color? borderColor;

  const ClinicalDialogScaffold({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.iconBackgroundColor,
    required this.title,
    required this.content,
    required this.actions,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return AlertDialog(
      backgroundColor: colors.surface,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: Row(
        children: [
          IconTileBadge(
            icon: icon,
            color: iconColor,
            backgroundColor: iconBackgroundColor,
            size: 38,
            iconSize: 19,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title.toLowerCase(),
                style: AppTypography.headlineSmall.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(child: content),
      actions: actions,
    );
  }
}

/// Reusable titled section block inside settings compliance and legal dialogs.
class ClinicalDialogParagraph extends StatelessWidget {
  final String title;
  final String body;

  const ClinicalDialogParagraph({
    super.key,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toLowerCase(),
            style: AppTypography.sans(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: colors.slateBlueLight,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            body,
            style: AppTypography.bodySmall.copyWith(
              fontSize: 13,
              height: 1.45,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
