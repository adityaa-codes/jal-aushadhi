import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../../../core/widgets/icon_tile_badge.dart';
import '../view_models/partner_view_model.dart';

/// Calm v2 alerts inbox showing missed-dose, hydration, low-stock, edit, and nudge alerts.
class PartnerAlertsScreen extends StatelessWidget {
  final PartnerViewModel viewModel;

  const PartnerAlertsScreen({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final colors = AppColors.of(context);
        final alerts = viewModel.alerts;
        return Scaffold(
          backgroundColor: colors.background,
          appBar: AppBar(
            backgroundColor: colors.background,
            elevation: 0,
            title: Text(
              'partner alerts (${viewModel.unreadAlertsCount})',
              style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
            ),
          ),
          body: SafeArea(
            child: alerts.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconTileBadge(
                            icon: Icons.notifications_none_rounded,
                            color: colors.slateBlue,
                            size: 44,
                            iconSize: 22,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'no partner alerts yet',
                            style: AppTypography.bodyMedium.copyWith(color: colors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: alerts.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final alert = alerts[index];
                      final isUrgent = alert.alertType.startsWith('missed_dose');
                      final accent = isUrgent ? colors.alertRed : colors.alertAmber;
                      return FocusableSurface(
                        semanticLabel: '${alert.title}. ${alert.body}',
                        shrinkWrap: false,
                        haptic: SurfaceHaptic.selection,
                        borderRadius: BorderRadius.circular(16),
                        decoration: BoxDecoration(
                          color: alert.isUnread
                              ? (isUrgent ? colors.alertRedMuted : colors.surface)
                              : colors.surface,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        padding: const EdgeInsets.all(14),
                        onTap: () => viewModel.markAlertRead(alert.id),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            IconTileBadge(
                              icon: isUrgent
                                  ? Icons.schedule_rounded
                                  : Icons.notifications_active_outlined,
                              color: alert.isUnread ? accent : colors.textTertiary,
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          alert.title.toLowerCase(),
                                          style: AppTypography.bodyMedium.copyWith(
                                            fontWeight: FontWeight.w600,
                                            color: isUrgent && alert.isUnread
                                                ? colors.alertRed
                                                : colors.textPrimary,
                                          ),
                                        ),
                                      ),
                                      if (alert.isUnread) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: accent.withValues(alpha: 0.16),
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            'new',
                                            style: AppTypography.sans(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: accent,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    alert.body.toLowerCase(),
                                    style: AppTypography.bodySmall.copyWith(
                                      color: colors.textSecondary,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}
