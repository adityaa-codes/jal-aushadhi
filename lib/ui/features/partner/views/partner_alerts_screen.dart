import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../view_models/partner_view_model.dart';

/// Alerts inbox showing missed-dose, hydration, low-stock, edit, and nudge alerts.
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
                      child: Text(
                        'no partner alerts yet.',
                        style: AppTypography.mono(color: colors.textSecondary),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: alerts.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final alert = alerts[index];
                      final isUrgent = alert.alertType.startsWith('missed_dose');
                      return InkWell(
                        onTap: () => viewModel.markAlertRead(alert.id),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            border: Border.all(
                              color: alert.isUnread
                                  ? (isUrgent ? colors.alertRed : colors.alertAmber)
                                  : colors.border,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      alert.title.toLowerCase(),
                                      style: AppTypography.mono(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: isUrgent ? colors.alertRed : colors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  if (alert.isUnread)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      color: colors.alertAmber,
                                      child: Text(
                                        'new',
                                        style: AppTypography.mono(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: colors.onPrimary,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                alert.body,
                                style: AppTypography.mono(
                                  fontSize: 12,
                                  color: colors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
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
