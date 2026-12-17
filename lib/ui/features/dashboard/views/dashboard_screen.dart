import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/medicine_dose_card.dart';
import '../../medicine/views/add_medicine_modal.dart';
import '../view_models/dashboard_view_model.dart';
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
    widget.viewModel.loadDashboard();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.viewModel, ThemeController.instance]),
      builder: (context, _) {
        final vm = widget.viewModel;
        final colors = AppColors.of(context);
        final nowFormatted = DateFormat('E, MMM d').format(DateTime.now()).toLowerCase();

        return Scaffold(
          body: SafeArea(
            child: RefreshIndicator(
              color: colors.slateBlue,
              backgroundColor: colors.surface,
              onRefresh: vm.loadDashboard,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                children: [
                  DashboardHeader(dateString: nowFormatted, viewModel: vm),
                  const SizedBox(height: 12),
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

  Widget _buildUpcomingMedsSection(DashboardViewModel vm, AppColorTokens colors) {
    final lowStockMeds = vm.allMeds.where((m) => m.isActive && m.isLowStock).toList();
    final extraLowStock =
        lowStockMeds.length > 1 ? ' +${lowStockMeds.length - 1} more' : '';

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
                  style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Semantics(
              button: true,
              label: 'View all medications',
              excludeSemantics: true,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: widget.onNavigateToMeds,
                  borderRadius: BorderRadius.circular(4),
                  focusColor: colors.borderFocused.withValues(alpha: 0.25),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    child: Center(
                      widthFactor: 1,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          'all →',
                          style: AppTypography.mono(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: colors.sage,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (lowStockMeds.isNotEmpty) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: colors.alertAmberMuted,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: colors.alertAmber.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                Icon(Icons.warning_amber_rounded, size: 16, color: colors.alertAmber),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'refill needed: ${lowStockMeds.first.name} (${lowStockMeds.first.currentStock} left · ${lowStockMeds.first.estimatedSupplyLabel})$extraLowStock',
                    style: AppTypography.mono(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.alertAmber,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'Open medicine locker',
                  excludeSemantics: true,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: widget.onNavigateToMeds,
                      borderRadius: BorderRadius.circular(4),
                      focusColor: colors.borderFocused.withValues(alpha: 0.25),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        child: Center(
                          widthFactor: 1,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(
                              'locker →',
                              style: AppTypography.mono(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: colors.alertAmber,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (vm.allMeds.isEmpty)
          _buildEmptyLockerCard(vm, colors)
        else if (vm.upcomingMeds.isEmpty)
          Container(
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
                    style: AppTypography.mono(fontSize: 12, color: colors.textSecondary),
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'Open medicine locker',
                  excludeSemantics: true,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: widget.onNavigateToMeds,
                      borderRadius: BorderRadius.circular(4),
                      focusColor: colors.borderFocused.withValues(alpha: 0.25),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        child: Center(
                          widthFactor: 1,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(
                              'locker →',
                              style: AppTypography.mono(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: colors.sage,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          )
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
                        color: med.isLowStock ? colors.alertAmber : colors.textTertiary,
                      ),
                    ),
                  ),
                ],
              ),
              onToggleDose: (action) async {
                await vm.toggleDose(med, action);
                if (!mounted) return;
                showDoseActionFeedback(context, med, vm.getTodayDoseStatus(med.id));
              },
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyLockerCard(DashboardViewModel vm, AppColorTokens colors) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colors.sageMuted.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colors.sage.withValues(alpha: 0.4)),
            ),
            child: Icon(Icons.medication_outlined, size: 22, color: colors.sage),
          ),
          const SizedBox(height: 12),
          Text(
            'locker is empty',
            style: AppTypography.headlineSmall.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'configure meal-correlated reminders, wake alarms & inventory tracking for your prescriptions.',
            style: AppTypography.mono(fontSize: 12, color: colors.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.sage,
              foregroundColor: colors.onPrimary,
              elevation: 0,
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
            ),
            onPressed: () {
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
            child: Text(
              '[+] add your first medicine to locker',
              style: AppTypography.mono(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: colors.onPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
