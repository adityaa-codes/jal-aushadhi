import 'package:material_ui/material_ui.dart';
import '../../../../../domain/models/partner/partner_link.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../../partner/view_models/partner_context_controller.dart';
import '../../view_models/dashboard_view_model.dart';
import '../activity_log_screen.dart';

/// Calm single-line header for v2 `today`: greeting, conditional `me | peer` toggle, and history icon.
class DashboardHeader extends StatelessWidget {
  final String dateString;
  final DashboardViewModel viewModel;
  final PartnerContextController? partnerContext;
  final List<PartnerLink> activeIncomingLinks;
  final VoidCallback? onOpenHistory;

  const DashboardHeader({
    super.key,
    required this.dateString,
    required this.viewModel,
    this.partnerContext,
    this.activeIncomingLinks = const [],
    this.onOpenHistory,
  });

  String _greetingForNow() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'good morning';
    if (hour < 17) return 'good afternoon';
    return 'good evening';
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final showPeerSwitch =
        partnerContext != null && activeIncomingLinks.isNotEmpty;

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Semantics(
                      header: true,
                      child: Text(
                        _greetingForNow(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.headlineMedium.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  if (showPeerSwitch) ...[
                    const SizedBox(width: 8),
                    _MePeerTogglePill(
                      controller: partnerContext!,
                      peer: activeIncomingLinks.first,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 1),
              Text(
                dateString,
                style: AppTypography.mono(
                  fontSize: 12,
                  color: colors.textTertiary,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: 'activity history',
          excludeFromSemantics: false,
          child: FocusableSurface(
            semanticLabel: 'activity history',
            minHeight: 34,
            scaleFactor: 0.95,
            borderRadius: BorderRadius.circular(10),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(10),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            onTap: onOpenHistory ??
                () {
                  Navigator.push<void>(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => ActivityLogScreen(dashboardVm: viewModel),
                    ),
                  );
                },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.history_rounded,
                  size: 16,
                  color: colors.textSecondary,
                ),
                const SizedBox(width: 5),
                Text(
                  'logs',
                  style: AppTypography.sans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MePeerTogglePill extends StatelessWidget {
  final PartnerContextController controller;
  final PartnerLink peer;

  const _MePeerTogglePill({
    required this.controller,
    required this.peer,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isViewingMe = controller.activePartner == null;
    final peerShort = peer.peerDisplayName.trim().toLowerCase().split(' ').first;

    return Container(
      height: 30,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SegOption(
            label: 'me',
            selected: isViewingMe,
            activeColor: colors.slateBlue,
            onTap: controller.selectMe,
          ),
          _SegOption(
            label: peerShort.isEmpty ? 'peer' : peerShort,
            selected: !isViewingMe,
            activeColor: colors.sage,
            onTap: () => controller.selectPartner(peer),
          ),
        ],
      ),
    );
  }
}

class _SegOption extends StatelessWidget {
  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  const _SegOption({
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return FocusableSurface(
      semanticLabel: 'switch view to $label',
      semanticSelected: selected,
      haptic: SurfaceHaptic.selection,
      minHeight: 26,
      minWidth: 36,
      borderRadius: BorderRadius.circular(999),
      decoration: BoxDecoration(
        color: selected ? activeColor.withValues(alpha: 0.16) : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      onTap: onTap,
      child: Text(
        label,
        style: AppTypography.sans(
          fontSize: 11.5,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? activeColor : colors.textSecondary,
        ),
      ),
    );
  }
}
