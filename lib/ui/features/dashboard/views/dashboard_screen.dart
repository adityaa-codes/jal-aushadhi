import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../../../core/widgets/medicine_dose_card.dart';
import '../../medicine/views/add_medicine_modal.dart';
import '../view_models/dashboard_view_model.dart';
import 'widgets/dashboard_empty_locker_card.dart';
import 'widgets/dashboard_header.dart';
import 'widgets/dashboard_today_log_card.dart';
import 'widgets/dashboard_water_card.dart';

class DashboardScreen extends StatefulWidget {
  final DashboardViewModel viewModel;
  final VoidCallback onNavigateToMeds;
  final VoidCallback onNavigateToWater;

  const DashboardScreen({
    super.key,
    required this.viewModel,
    required this.onNavigateToMeds,
    required this.onNavigateToWater,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    if (!widget.viewModel.hasLoaded && !widget.viewModel.isLoading) {
      widget.viewModel.loadDashboard();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final colors = AppColors.of(context);
        final nowFormatted =
            DateFormat('E, MMM d').format(DateTime.now()).toLowerCase();

        return Scaffold(
          body: SafeArea(
            child: RefreshIndicator(
              color: colors.slateBlue,
              backgroundColor: colors.surface,
              onRefresh: vm.loadDashboard,
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                children: [
                  DashboardHeader(dateString: nowFormatted, viewModel: vm),
                  const SizedBox(height: 12),
                  if (vm.errorMessage != null) ...[
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: colors.alertRedMuted,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: colors.alertRed.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Text(
                          vm.errorMessage!,
                          style: AppTypography.mono(
                            fontSize: 12,
                            color: colors.alertRed,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  DashboardWaterCard(viewModel: vm),
                  const SizedBox(height: 14),
                  _buildUpcomingMedsSection(vm, colors),
                  const SizedBox(height: 14),
                  DashboardTodayLogCard(viewModel: vm),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildUpcomingMedsSection(
    DashboardViewModel vm,
    AppColorTokens colors,
  ) {
    final lowStockMeds = vm.activeLowStockMedicines;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  'doses',
                  style: AppTypography.headlineSmall.copyWith(
                    color: colors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FocusableSurface(
              semanticLabel: 'View all medications',
              borderRadius: BorderRadius.circular(4),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              onTap: widget.onNavigateToMeds,
              child: Text(
                'all →',
                style: AppTypography.mono(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colors.sage,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (lowStockMeds.isNotEmpty)
          DashboardLowStockBanner(
            medicineName: lowStockMeds.first.name,
            currentStock: lowStockMeds.first.currentStock,
            supplyLabel: lowStockMeds.first.estimatedSupplyLabel,
            extraCount: lowStockMeds.length - 1,
            onOpenLocker: widget.onNavigateToMeds,
          ),
        if (vm.allMeds.isEmpty)
          DashboardEmptyLockerCard(
            onAddFirstMedicine: () {
              AddMedicineModal.show(
                context,
                onSave: (med) async {
                  await vm.addMedicine(med);
                  if (mounted) {
                    AppFeedback.show(
                      context,
                      message: '✓ ${med.name} added to locker',
                      accentColor: colors.sage,
                    );
                  }
                },
              );
            },
          )
        else if (vm.upcomingMeds.isEmpty)
          _buildNoScheduledTodayCard(vm, colors)
        else
          ...vm.upcomingMeds.map(
            (med) => MedicineDoseCard(
              medicine: med,
              status: vm.getTodayDoseStatus(med.id),
              emphasizeCriticalBorder: true,
              showStatusChip: true,
              headerTrailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (med.isLowStock) ...[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: colors.alertAmber,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      '${med.currentStock} left (${med.estimatedSupplyLabel})',
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.mono(
                        fontSize: 12,
                        color: med.isLowStock
                            ? colors.alertAmber
                            : colors.textTertiary,
                      ),
                    ),
                  ),
                ],
              ),
              onToggleDose: (action) async {
                await vm.toggleDose(med, action);
                if (!mounted) return;
                showDoseActionFeedback(
                  context,
                  med,
                  vm.getTodayDoseStatus(med.id),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildNoScheduledTodayCard(
    DashboardViewModel vm,
    AppColorTokens colors,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Icon(Icons.event_available_outlined, size: 18, color: colors.sage),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'no scheduled doses for today (${vm.allMeds.length} in locker)',
              style: AppTypography.mono(
                fontSize: 12,
                color: colors.textSecondary,
              ),
            ),
          ),
          FocusableSurface(
            semanticLabel: 'Open medicine locker',
            borderRadius: BorderRadius.circular(4),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            onTap: widget.onNavigateToMeds,
            child: Text(
              'locker →',
              style: AppTypography.mono(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: colors.sage,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
