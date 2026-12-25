import 'package:material_ui/material_ui.dart';
import '../../../../../domain/models/partner/partner_link.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../view_models/partner_context_controller.dart';

/// Prompts explicit confirmation naming the partner before any remote write (Q18 guardrail 2).
Future<bool> confirmPartnerAction(
  BuildContext context, {
  required String ownerName,
  required String title,
  required String actionLabel,
  String? detail,
  bool isDestructive = false,
}) async {
  final colors = AppColors.of(context);
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
        side: BorderSide(
          color: isDestructive ? colors.alertRed : colors.alertAmber,
        ),
      ),
      title: Text(
        title.toLowerCase(),
        style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
      ),
      content: Text(
        detail ?? "this will update $ownerName's regimen.",
        style: AppTypography.mono(fontSize: 13, color: colors.textSecondary, height: 1.4),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(
            'cancel',
            style: AppTypography.mono(color: colors.textSecondary),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: isDestructive ? colors.alertRed : colors.slateBlue,
            foregroundColor: colors.onPrimary,
            minimumSize: const Size(48, 48),
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(
            actionLabel.toLowerCase(),
            style: AppTypography.mono(
              fontWeight: FontWeight.w700,
              color: colors.onPrimary,
            ),
          ),
        ),
      ],
    ),
  );
  return result == true;
}

/// Top `Me / <Partner>` switcher and persistent amber guardrail banner (Q18 guardrail 1).
/// Only renders when at least one active incoming partner link exists.
class PartnerContextBanner extends StatelessWidget {
  final PartnerContextController controller;
  final List<PartnerLink> activeIncomingLinks;
  final VoidCallback? onOpenPartnerDetail;

  const PartnerContextBanner({
    super.key,
    required this.controller,
    required this.activeIncomingLinks,
    this.onOpenPartnerDetail,
  });

  @override
  Widget build(BuildContext context) {
    if (activeIncomingLinks.isEmpty) {
      return const SizedBox.shrink();
    }
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final colors = AppColors.of(context);
        final active = controller.activePartner;
        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: active == null ? colors.surface : colors.alertAmberMuted,
            border: Border(
              bottom: BorderSide(
                color: active == null ? colors.border : colors.alertAmber,
              ),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _ContextPill(
                      label: 'me',
                      selected: active == null,
                      accentColor: colors.slateBlue,
                      onTap: controller.selectMe,
                    ),
                    const SizedBox(width: 8),
                    for (final link in activeIncomingLinks) ...[
                      _ContextPill(
                        label: link.peerDisplayName.toLowerCase(),
                        selected: active?.id == link.id,
                        accentColor: colors.alertAmber,
                        onTap: () => controller.selectPartner(link),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              if (active != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.lock_outline,
                      size: 14,
                      color: colors.alertAmber,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        active.scopes.canManageMeds || active.scopes.canLogOnBehalf
                            ? "managing ${active.peerDisplayName.toLowerCase()}'s regimen · ${active.peerTimezoneId.toLowerCase()}"
                            : "viewing ${active.peerDisplayName.toLowerCase()}'s regimen · ${active.peerTimezoneId.toLowerCase()}",
                        style: AppTypography.mono(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: colors.alertAmber,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (onOpenPartnerDetail != null)
                      TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: onOpenPartnerDetail,
                        child: Text(
                          'open',
                          style: AppTypography.mono(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ContextPill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  const _ContextPill({
    required this.label,
    required this.selected,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40, minWidth: 56),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? accentColor : colors.surfaceElevated,
            border: Border.all(
              color: selected ? accentColor : colors.border,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppTypography.mono(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? colors.onPrimary : colors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
