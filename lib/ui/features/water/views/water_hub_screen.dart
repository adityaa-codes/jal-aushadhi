import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/offline_badge.dart';
import '../../../core/widgets/themed_time_picker.dart';
import '../view_models/water_view_model.dart';
import 'widgets/water_cadence_card.dart';
import 'widgets/water_hero_card.dart';
import 'widgets/water_quick_log_card.dart';
import 'widgets/water_today_logs_card.dart';
import 'widgets/water_weekly_trend_card.dart';

class WaterHubScreen extends StatefulWidget {
  final WaterViewModel viewModel;

  const WaterHubScreen({super.key, required this.viewModel});

  @override
  State<WaterHubScreen> createState() => _WaterHubScreenState();
}

class _WaterHubScreenState extends State<WaterHubScreen> {
  int _customStepperMl = 350;
  TimeOfDay? _customTime;

  @override
  void initState() {
    super.initState();
    if (!widget.viewModel.hasLoaded && !widget.viewModel.isLoading) {
      widget.viewModel.loadWaterData();
    }
  }

  Future<void> _logWaterWithFeedback(
    WaterViewModel vm,
    int amount, {
    String mealContext = 'interval',
    DateTime? customTime,
  }) async {
    if (amount <= 0) return;

    final now = DateTime.now();
    DateTime logTime = customTime ?? now;
    final usedCustomPickerTime = customTime == null && _customTime != null;
    if (usedCustomPickerTime) {
      logTime = DateTime(
        now.year,
        now.month,
        now.day,
        _customTime!.hour,
        _customTime!.minute,
      );
    }

    final log = await vm.logWater(
      amount,
      mealContext: mealContext,
      timestamp: logTime,
    );
    if (usedCustomPickerTime && mounted) {
      setState(() => _customTime = null);
    }
    if (log == null || !mounted) return;
    final timeStr = DateFormat('HH:mm').format(logTime);

    final colors = AppColors.of(context);
    AppFeedback.show(
      context,
      message: '✓ +${amount}ml logged at $timeStr',
      actionLabel: 'undo',
      accentColor: colors.slateBlue,
      onAction: () async {
        await vm.deleteWaterLog(log.id);
        if (mounted) {
          AppFeedback.show(
            context,
            message: 'log removed (-${amount}ml)',
            accentColor: AppColors.of(context).textTertiary,
          );
        }
      },
    );
  }

  Future<void> _confirmMissedSlotLog(
    WaterViewModel vm,
    CadenceSlot slot,
  ) async {
    final colors = AppColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.border, width: 1.2),
          borderRadius: BorderRadius.circular(14),
        ),
        title: Semantics(
          header: true,
          child: Text(
            'log missed slot?',
            style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
          ),
        ),
        content: SingleChildScrollView(
          child: Text(
            'record ${slot.recommendedMl} ml retroactively for "${slot.label}" at ${slot.scheduledTime}?',
            style: AppTypography.mono(fontSize: 12.5, color: colors.textSecondary),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'cancel',
              style: AppTypography.mono(fontSize: 13, color: colors.textSecondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.slateBlue,
              foregroundColor: colors.onPrimary,
              minimumSize: const Size(48, 48),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'log ${slot.recommendedMl}ml',
              style: AppTypography.mono(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.onPrimary,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _logWaterWithFeedback(
        vm,
        slot.recommendedMl,
        mealContext: slot.label,
        customTime: slot.scheduledAt,
      );
    }
  }

  Future<void> _pickCustomTime() async {
    final initial = _customTime ?? TimeOfDay.now();
    final picked = await showThemedTimeOfDayPicker(
      context,
      initialTime: initial,
    );
    if (picked != null && mounted) {
      setState(() => _customTime = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final colors = AppColors.of(context);
        final percentage = (vm.progressFraction * 100).round();

        return Scaffold(
          body: SafeArea(
            child: RefreshIndicator(
              color: colors.slateBlue,
              backgroundColor: colors.surface,
              onRefresh: vm.loadWaterData,
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                'water',
                                style: AppTypography.headlineLarge.copyWith(
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$percentage% done · ${vm.remainingMl} ml left',
                              style: AppTypography.mono(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: colors.slateBlue,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      OfflineBadge(text: 'offline', dotColor: colors.slateBlue),
                    ],
                  ),
                  const SizedBox(height: 14),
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
                    const SizedBox(height: 14),
                  ],
                  WaterHeroCard(viewModel: vm, percentage: percentage),
                  const SizedBox(height: 14),
                  WaterQuickLogCard(
                    viewModel: vm,
                    customStepperMl: _customStepperMl,
                    customTime: _customTime,
                    onPickCustomTime: _pickCustomTime,
                    onResetCustomTime: () => setState(() => _customTime = null),
                    onDecrementStepper: () {
                      if (_customStepperMl > 50) {
                        vm.playSelectionHaptic();
                        setState(() => _customStepperMl = (_customStepperMl - 50).clamp(50, 2000));
                      }
                    },
                    onIncrementStepper: () {
                      if (_customStepperMl < 2000) {
                        vm.playSelectionHaptic();
                        setState(() => _customStepperMl = (_customStepperMl + 50).clamp(50, 2000));
                      }
                    },
                    onQuickLog: (amount, mealContext) => _logWaterWithFeedback(
                      vm,
                      amount,
                      mealContext: mealContext,
                    ),
                  ),
                  const SizedBox(height: 14),
                  WaterTodayLogsCard(
                    logs: vm.todayLogs,
                    onDeleteLog: (log) async {
                      await vm.deleteWaterLog(log.id);
                      if (context.mounted) {
                        AppFeedback.show(
                          context,
                          message: 'log removed (-${log.amountMl}ml)',
                          accentColor: AppColors.of(context).textTertiary,
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  WaterCadenceCard(
                    viewModel: vm,
                    onLogSlot: (slot) => _logWaterWithFeedback(
                      vm,
                      slot.recommendedMl,
                      mealContext: slot.label,
                      customTime: slot.scheduledAt,
                    ),
                    onConfirmMissedSlot: (slot) => _confirmMissedSlotLog(vm, slot),
                    onUnlogSlot: (matchedLog) async {
                      await vm.deleteWaterLog(matchedLog.id);
                      if (context.mounted) {
                        AppFeedback.show(
                          context,
                          message:
                              'unlogged ${matchedLog.mealContext} (-${matchedLog.amountMl}ml)',
                          accentColor: AppColors.of(context).textTertiary,
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  WaterWeeklyTrendCard(viewModel: vm),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
