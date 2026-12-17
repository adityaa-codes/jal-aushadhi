import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/monochrome_fill_bar.dart';
import '../../../core/widgets/dose_toggle_group.dart';
import '../../../core/widgets/tactile_pressable.dart';
import '../../../core/widgets/app_feedback.dart';
import '../view_models/dashboard_view_model.dart';
import '../../../../domain/models/medicine.dart';
import '../../medicine/views/add_medicine_modal.dart';
import 'activity_log_screen.dart';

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
        final nowFormatted = DateFormat('E, MMM d').format(DateTime.now()).toLowerCase();

        return Scaffold(
          body: SafeArea(
            child: RefreshIndicator(
              color: AppColors.slateBlue,
              backgroundColor: AppColors.surface,
              onRefresh: vm.loadDashboard,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                children: [
                  // 1. Header with White/Dark Mode toggle
                  _buildHeader(nowFormatted),
                  const SizedBox(height: 12),

                  // 2. Water Progress Card
                  _buildWaterCard(vm),
                  const SizedBox(height: 14),

                  // 3. Upcoming Medicines Section
                  _buildUpcomingMedsSection(vm),
                  const SizedBox(height: 14),

                  // 4. Today's Activity Log
                  _buildTodayLogSection(vm),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(String dateString) {
    return ListenableBuilder(
      listenable: ThemeController.instance,
      builder: (context, _) {
        final isDark = ThemeController.instance.isDarkMode;

        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('jal aushadhi', style: AppTypography.headlineLarge),
                  const SizedBox(height: 2),
                  Text(
                    dateString,
                    style: AppTypography.mono(fontSize: 12.5, color: AppColors.textSecondary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: isDark ? 'Switch to light mode' : 'Switch to dark mode',
              child: Semantics(
                label: isDark ? 'Switch to light mode' : 'Switch to dark mode',
                button: true,
                child: InkWell(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    ThemeController.instance.toggle();
                  },
                  borderRadius: BorderRadius.circular(6),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: AppColors.border),
                    ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedRotation(
                            turns: isDark ? 0.0 : 0.5,
                            duration: const Duration(milliseconds: 320),
                            curve: Curves.easeInOutCubic,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              transitionBuilder: (child, animation) {
                                return ScaleTransition(
                                  scale: animation,
                                  child: FadeTransition(opacity: animation, child: child),
                                );
                              },
                              child: Icon(
                                isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                                key: ValueKey<bool>(isDark),
                                size: 13,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: Text(
                              isDark ? 'white' : 'dark',
                              key: ValueKey<bool>(isDark),
                              style: AppTypography.mono(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildWaterCard(DashboardViewModel vm) {
    final percentage = (vm.waterProgress * 100).round();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('water', style: AppTypography.labelMono.copyWith(color: AppColors.slateBlue)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.slateBlueMuted,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppColors.slateBlue.withValues(alpha: 0.3)),
                ),
                child: Text('$percentage%',
                    style: AppTypography.mono(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.slateBlue)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  '${NumberFormat('#,###').format(vm.todayWaterMl)} / ${NumberFormat('#,###').format(vm.dailyTargetMl)} ml',
                  style: AppTypography.mono(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text('${vm.remainingWaterMl} ml left',
                  style: AppTypography.mono(fontSize: 12, color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: 8),
          MonochromeFillBar(
            progress: vm.waterProgress,
            fillColor: AppColors.slateBlue,
            height: 8,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildQuickWaterBtn('+150ml', () => _quickAddWater(vm, 150)),
              const SizedBox(width: 6),
              _buildQuickWaterBtn('+250ml', () => _quickAddWater(vm, 250)),
              const SizedBox(width: 6),
              _buildQuickWaterBtn('+500ml', () => _quickAddWater(vm, 500)),
              const SizedBox(width: 6),
              _buildQuickWaterBtn('+custom', () => _showCustomWaterDialog(vm)),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _quickAddWater(DashboardViewModel vm, int amount) async {
    final now = DateTime.now();
    final log = await vm.quickAddWater(amount, timestamp: now);
    final timeStr = DateFormat('HH:mm').format(now);
    if (!mounted) return;
    AppFeedback.show(
      context,
      message: '✓ +${amount}ml logged at $timeStr',
      actionLabel: 'undo',
      accentColor: AppColors.slateBlue,
      onAction: () async {
        await vm.deleteWaterLog(log.id);
        if (mounted) {
          AppFeedback.show(context, message: 'log removed (-${amount}ml)');
        }
      },
    );
  }

  Widget _buildQuickWaterBtn(String label, VoidCallback onTap) {
    return Expanded(
      child: TactilePressable(
        onTap: onTap,
        scaleFactor: 0.94,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: AppColors.border),
          ),
          alignment: Alignment.center,
          child: Text(label, style: AppTypography.mono(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
        ),
      ),
    );
  }

  Widget _buildUpcomingMedsSection(DashboardViewModel vm) {
    final lowStockMeds = vm.upcomingMeds.where((m) => m.isLowStock).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('doses', style: AppTypography.headlineSmall),
            InkWell(
              onTap: widget.onNavigateToMeds,
              child: Text('all →', style: AppTypography.mono(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.sage)),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Low stock advance warning banner on Dashboard
        if (lowStockMeds.isNotEmpty) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.alertAmberMuted,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.alertAmber.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                Icon(Icons.warning_amber_rounded, size: 16, color: AppColors.alertAmber),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'refill needed: ${lowStockMeds.first.name} (${lowStockMeds.first.currentStock} left · ${lowStockMeds.first.estimatedDaysLeft}d)',
                    style: AppTypography.mono(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.alertAmber),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                InkWell(
                  onTap: widget.onNavigateToMeds,
                  child: Text('locker →', style: AppTypography.mono(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.alertAmber)),
                ),
              ],
            ),
          ),
        ],

        if (vm.upcomingMeds.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.sageMuted.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.sage.withValues(alpha: 0.4)),
                  ),
                  child: Icon(Icons.medication_outlined, size: 22, color: AppColors.sage),
                ),
                const SizedBox(height: 12),
                Text(
                  'locker is empty',
                  style: AppTypography.headlineSmall.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'configure meal-correlated reminders, wake alarms & inventory tracking for your prescriptions.',
                  style: AppTypography.mono(fontSize: 12, color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.sage,
                    foregroundColor: AppColors.onPrimary,
                    elevation: 0,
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
                            accentColor: AppColors.sage,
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
                      color: AppColors.onPrimary,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          ...vm.upcomingMeds.map((med) => _buildMedicineDoseCard(med, vm)),
      ],
    );
  }

  Widget _buildMedicineDoseCard(Medicine med, DashboardViewModel vm) {
    final status = vm.getTodayDoseStatus(med.id);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: status?.action == 'taken'
              ? AppColors.sage
              : (med.isCritical
                  ? AppColors.alertRed.withValues(alpha: 0.8)
                  : (med.isLowStock ? AppColors.alertAmber.withValues(alpha: 0.7) : AppColors.border)),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        '${med.name} ${med.dosage}${med.unit}',
                        style: AppTypography.mono(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: status?.action == 'taken' ? AppColors.sage : AppColors.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (med.isCritical) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: AppColors.alertRedMuted,
                          border: Border.all(color: AppColors.alertRed.withValues(alpha: 0.6)),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          'critical',
                          style: AppTypography.mono(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.alertRed),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (med.isLowStock) ...[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: AppColors.alertAmber,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    '${med.currentStock} left (${med.estimatedDaysLeft}d)',
                    style: AppTypography.mono(
                      fontSize: 12,
                      color: med.isLowStock ? AppColors.alertAmber : AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 3),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${med.scheduledTime} · ${med.foodTiming}',
                  style: AppTypography.mono(fontSize: 12, color: AppColors.textSecondary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (status != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: status.action == 'taken'
                        ? AppColors.sageMuted
                        : (status.action == 'snooze' ? AppColors.alertAmberMuted : AppColors.surfaceElevated),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    status.action == 'taken'
                        ? '✓ ${DateFormat('HH:mm').format(status.timestamp)}'
                        : (status.action == 'snooze' ? '⏰ +15m' : '✕ skipped'),
                    style: AppTypography.mono(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: status.action == 'taken'
                          ? AppColors.sage
                          : (status.action == 'snooze' ? AppColors.alertAmber : AppColors.textTertiary),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),

          // Interactive 3-way toggle: taken / snooze / skip
          DoseToggleGroup(
            currentAction: status?.action,
            onToggle: (action) async {
              await vm.toggleDose(med, action);
              if (!mounted) return;
              final newStatus = vm.getTodayDoseStatus(med.id);
              final msg = newStatus == null
                  ? '↺ ${med.name} cleared'
                  : (newStatus.action == 'taken'
                      ? '✓ ${med.name} taken'
                      : (newStatus.action == 'snooze' ? '⏰ ${med.name} snoozed (+15m)' : '✕ ${med.name} skipped'));
              AppFeedback.show(
                context,
                message: msg,
                accentColor: newStatus?.action == 'taken' ? AppColors.sage : AppColors.alertAmber,
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTodayLogSection(DashboardViewModel vm) {
    final allEvents = <_TimelineItem>[];

    for (final dl in vm.todayDoseLogs) {
      allEvents.add(_TimelineItem(
        id: dl.id,
        timestamp: dl.timestamp,
        title: '${dl.action}: ${dl.medicineName}',
        icon: dl.action == 'taken' ? Icons.check : (dl.action == 'snooze' ? Icons.snooze : Icons.skip_next),
        accentColor: dl.action == 'taken' ? AppColors.sage : (dl.action == 'snooze' ? AppColors.alertAmber : AppColors.textSecondary),
        isWater: false,
        medicineId: dl.medicineId,
        action: dl.action,
      ));
    }

    for (final wl in vm.todayWaterLogs) {
      allEvents.add(_TimelineItem(
        id: wl.id,
        timestamp: wl.timestamp,
        title: '+${wl.amountMl}ml water',
        icon: Icons.water_drop_outlined,
        accentColor: AppColors.slateBlue,
        isWater: true,
        amountMl: wl.amountMl,
      ));
    }

    allEvents.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ActivityLogScreen(dashboardVm: vm),
                ),
              );
            },
            borderRadius: BorderRadius.circular(4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Text("log", style: AppTypography.headlineSmall),
                    const SizedBox(width: 8),
                    Text('${allEvents.length} items', style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary)),
                  ],
                ),
                TactilePressable(
                  scaleFactor: 0.92,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ActivityLogScreen(dashboardVm: vm),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'full log →',
                          style: AppTypography.mono(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.slateBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (allEvents.isEmpty) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'no activity logged today',
                style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary),
              ),
            ),
          ] else ...[
            const SizedBox(height: 10),
            ...allEvents.take(6).map((e) {
            final timeStr = DateFormat('HH:mm').format(e.timestamp);
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: e.accentColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    alignment: Alignment.center,
                    child: Icon(e.icon, size: 13, color: e.accentColor),
                  ),
                  const SizedBox(width: 8),
                  Text(timeStr, style: AppTypography.mono(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textTertiary)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      e.title,
                      style: AppTypography.mono(fontSize: 12.5, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Tooltip(
                    message: 'Remove entry',
                    child: Semantics(
                      label: 'Remove entry',
                      button: true,
                      child: TactilePressable(
                        scaleFactor: 0.85,
                        onTap: () async {
                          if (e.isWater) {
                            await vm.deleteWaterLog(e.id);
                            if (mounted) {
                              AppFeedback.show(
                                context,
                                message: 'log removed (-${e.amountMl}ml)',
                                accentColor: AppColors.textTertiary,
                              );
                            }
                          } else if (e.medicineId != null) {
                            final med = vm.upcomingMeds.cast<Medicine?>().firstWhere(
                                  (m) => m?.id == e.medicineId,
                                  orElse: () => null,
                                );
                            if (med != null) {
                              await vm.toggleDose(med, e.action ?? 'taken');
                              if (mounted) {
                                AppFeedback.show(
                                  context,
                                  message: '↺ ${med.name} cleared',
                                  accentColor: AppColors.textTertiary,
                                );
                              }
                            }
                          }
                        },
                        child: Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          child: Icon(Icons.close, size: 14, color: AppColors.textTertiary),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          ],
        ],
      ),
    );
  }

  void _showCustomWaterDialog(DashboardViewModel vm) {
    int customAmount = 300;
    TimeOfDay selectedTime = TimeOfDay.now();

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final now = DateTime.now();
            final timeStr = '${selectedTime.hour.toString().padLeft(2, '0')}:${selectedTime.minute.toString().padLeft(2, '0')}';

            return AlertDialog(
              backgroundColor: AppColors.surface,
              shape: RoundedRectangleBorder(
                side: BorderSide(color: AppColors.border, width: 1.2),
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.slateBlueMuted.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.slateBlue.withValues(alpha: 0.3)),
                    ),
                    child: Icon(Icons.water_drop_outlined, size: 20, color: AppColors.slateBlueLight),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text('custom water', style: AppTypography.headlineSmall.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            onPressed: () {
                              if (customAmount > 50) {
                                HapticFeedback.selectionClick();
                                setDialogState(() => customAmount -= 50);
                              }
                            },
                            icon: const Icon(Icons.remove, size: 20),
                            color: AppColors.textPrimary,
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '$customAmount',
                                style: AppTypography.mono(fontSize: 30, fontWeight: FontWeight.w800, color: AppColors.slateBlueLight),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'ml',
                                style: AppTypography.mono(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textTertiary),
                              ),
                            ],
                          ),
                          IconButton(
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              setDialogState(() => customAmount += 50);
                            },
                            icon: const Icon(Icons.add, size: 20),
                            color: AppColors.textPrimary,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [150, 250, 350, 500].map((preset) {
                        final isSelected = customAmount == preset;
                        return InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setDialogState(() => customAmount = preset);
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: isSelected ? AppColors.slateBlueMuted.withValues(alpha: 0.35) : AppColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isSelected ? AppColors.slateBlue : AppColors.border,
                              ),
                            ),
                            child: Text(
                              '${preset}ml',
                              style: AppTypography.mono(
                                fontSize: 12,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                color: isSelected ? AppColors.slateBlueLight : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    InkWell(
                      onTap: () async {
                        final picked = await showTimePicker(context: ctx, initialTime: selectedTime);
                        if (picked != null) setDialogState(() => selectedTime = picked);
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.access_time, size: 16, color: AppColors.slateBlueLight),
                            const SizedBox(width: 8),
                            Text('logged at $timeStr', style: AppTypography.mono(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                            const SizedBox(width: 6),
                            Text('(change)', style: AppTypography.mono(fontSize: 12, color: AppColors.slateBlueLight)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text('cancel', style: AppTypography.mono(fontSize: 13, color: AppColors.textSecondary)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.slateBlue,
                    foregroundColor: AppColors.onPrimary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  ),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    final logDate = DateTime(now.year, now.month, now.day, selectedTime.hour, selectedTime.minute);
                    final log = await vm.quickAddWater(customAmount, mealContext: 'custom', timestamp: logDate);
                    if (mounted) {
                      AppFeedback.show(
                        context,
                        message: '✓ +${customAmount}ml logged at $timeStr',
                        actionLabel: 'undo',
                        accentColor: AppColors.slateBlue,
                        onAction: () async {
                          await vm.deleteWaterLog(log.id);
                          if (mounted) AppFeedback.show(context, message: 'log removed (-${customAmount}ml)');
                        },
                      );
                    }
                  },
                  child: Text('log water', style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.onPrimary)),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _TimelineItem {
  final String id;
  final DateTime timestamp;
  final String title;
  final IconData icon;
  final Color accentColor;
  final bool isWater;
  final int? amountMl;
  final String? medicineId;
  final String? action;

  _TimelineItem({
    required this.id,
    required this.timestamp,
    required this.title,
    required this.icon,
    required this.accentColor,
    this.isWater = false,
    this.amountMl,
    this.medicineId,
    this.action,
  });
}
