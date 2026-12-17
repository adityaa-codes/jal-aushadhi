import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/monochrome_fill_bar.dart';
import '../../../core/widgets/offline_badge.dart';
import '../../../core/widgets/stepper_control.dart';
import '../../../core/widgets/tactile_pressable.dart';
import '../../../../domain/models/water_log.dart';
import '../view_models/water_view_model.dart';
import '../../../core/theme/theme_controller.dart';

class WaterHubScreen extends StatefulWidget {
  final WaterViewModel viewModel;

  const WaterHubScreen({super.key, required this.viewModel});

  @override
  State<WaterHubScreen> createState() => _WaterHubScreenState();
}

class _WaterHubScreenState extends State<WaterHubScreen> {
  int _customStepperMl = 350;
  TimeOfDay? _customTime; // null means now

  @override
  void initState() {
    super.initState();
    widget.viewModel.loadWaterData();
  }

  Future<void> _logWaterWithFeedback(
    WaterViewModel vm,
    int amount, {
    String mealContext = 'interval',
    DateTime? customTime,
  }) async {
    final now = DateTime.now();
    DateTime logTime = customTime ?? now;
    if (customTime == null && _customTime != null) {
      logTime = DateTime(now.year, now.month, now.day, _customTime!.hour, _customTime!.minute);
    }

    final log = await vm.logWater(amount, mealContext: mealContext, timestamp: logTime);
    final timeStr = DateFormat('HH:mm').format(logTime);

    if (!mounted) return;
    AppFeedback.show(
      context,
      message: '✓ +${amount}ml logged at $timeStr',
      actionLabel: 'undo',
      accentColor: AppColors.slateBlue,
      onAction: () async {
        await vm.deleteWaterLog(log.id);
        if (mounted) {
          AppFeedback.show(
            context,
            message: 'log removed (-${amount}ml)',
            accentColor: AppColors.textTertiary,
          );
        }
      },
    );
  }

  Future<void> _pickCustomTime() async {
    final initial = _customTime ?? TimeOfDay.now();
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.dark(
              primary: AppColors.slateBlue,
              surface: AppColors.surface,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _customTime = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.viewModel, ThemeController.instance]),
      builder: (context, _) {
        final vm = widget.viewModel;
        final percentage = (vm.progressFraction * 100).round();

        return Scaffold(
          body: SafeArea(
            child: RefreshIndicator(
              color: AppColors.slateBlue,
              backgroundColor: AppColors.surface,
              onRefresh: vm.loadWaterData,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                children: [
                  // 1. Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('water', style: AppTypography.headlineLarge),
                            const SizedBox(height: 2),
                            Text(
                              '$percentage% done · ${vm.remainingMl} ml left',
                              style: AppTypography.mono(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.slateBlue),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      OfflineBadge(text: 'offline', dotColor: AppColors.slateBlue),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // 2. Hero Progress Card
                  _buildHeroCard(vm, percentage),
                  const SizedBox(height: 14),

                  // 3. Quick Log Container
                  _buildQuickLogContainer(vm),
                  const SizedBox(height: 14),

                  // 4. Today's Log List
                  _buildTodayLogsSection(vm),
                  const SizedBox(height: 14),

                  // 5. Smart Meal-Aware Reminder Cadence (Dynamic)
                  _buildCadenceSection(vm),
                  const SizedBox(height: 14),

                  // 6. 7-Day Intake Audit Chart
                  _buildWeeklyAuditChart(vm),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeroCard(WaterViewModel vm, int percentage) {
    final effectiveTarget = vm.settings.effectiveDailyTargetMl;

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
              Text('today', style: AppTypography.labelMono),
              Flexible(
                child: Text(
                  '${vm.remainingMl} ml left',
                  style: AppTypography.mono(fontSize: 12.5, color: AppColors.textSecondary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        '${NumberFormat('#,###').format(vm.todayTotalMl)} / ${NumberFormat('#,###').format(effectiveTarget)} ml',
                        style: AppTypography.mono(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.slateBlueLight),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (vm.settings.customTargetWaterMl != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.slateBlueMuted,
                          borderRadius: BorderRadius.circular(3),
                          border: Border.all(color: AppColors.slateBlue.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          'custom target',
                          style: AppTypography.mono(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.slateBlue),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.slateBlueMuted,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppColors.slateBlue.withValues(alpha: 0.3)),
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: child),
                  child: Text(
                    '$percentage%',
                    key: ValueKey<int>(percentage),
                    style: AppTypography.mono(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.slateBlue),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          MonochromeFillBar(
            progress: vm.progressFraction,
            fillColor: AppColors.slateBlue,
            height: 8,
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Icon(Icons.calculate_outlined, size: 14, color: AppColors.textTertiary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    vm.settings.customTargetWaterMl != null
                        ? 'custom goal · formula was ${vm.settings.computedDailyTargetMl} ml (${vm.settings.bodyWeightKg.round()}kg · ${vm.settings.calorieTarget} kcal)'
                        : '${vm.settings.bodyWeightKg.round()}kg · ${vm.settings.calorieTarget} kcal',
                    style: AppTypography.mono(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickLogContainer(WaterViewModel vm) {
    final nowTime = DateFormat('HH:mm').format(DateTime.now());
    final displayTime = _customTime != null
        ? '${_customTime!.hour.toString().padLeft(2, '0')}:${_customTime!.minute.toString().padLeft(2, '0')}'
        : '$nowTime (now)';

    void logPreset(int amount) {
      final activeDue = vm.dynamicCadenceSlots.where((s) => !s.isBuffer && !s.isLogged).firstOrNull;
      final contextLabel = activeDue?.label ?? 'quick';
      _logWaterWithFeedback(vm, amount, mealContext: contextLabel);
    }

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
              Expanded(
                child: Text('quick add', style: AppTypography.labelMono, overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: 8),
              // Time selector badge & reset button
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Tooltip(
                    message: 'Select log time',
                    child: Semantics(
                      label: 'Log time: $displayTime',
                      button: true,
                      child: TactilePressable(
                        onTap: _pickCustomTime,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: _customTime != null ? AppColors.slateBlue : AppColors.border,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.access_time, size: 12, color: _customTime != null ? AppColors.slateBlue : AppColors.textSecondary),
                              const SizedBox(width: 4),
                              Text(
                                displayTime,
                                style: AppTypography.mono(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: _customTime != null ? AppColors.slateBlue : AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (_customTime != null) ...[
                    const SizedBox(width: 2),
                    Tooltip(
                      message: 'Reset to default time',
                      child: Semantics(
                        label: 'Reset to default time',
                        button: true,
                        child: TactilePressable(
                          scaleFactor: 0.9,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            setState(() => _customTime = null);
                          },
                          child: Container(
                            width: 44,
                            height: 44,
                            alignment: Alignment.center,
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: AppColors.surfaceElevated,
                                shape: BoxShape.circle,
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Icon(Icons.close, size: 13, color: AppColors.textTertiary),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _buildPresetBtn('+150 ml', () => logPreset(150)),
              const SizedBox(width: 6),
              _buildPresetBtn('+250 ml', () => logPreset(250)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _buildPresetBtn('+500 ml', () => logPreset(500)),
              const SizedBox(width: 6),
              _buildPresetBtn('+750 ml', () => logPreset(750)),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 8,
            children: [
              Text('custom:', style: AppTypography.mono(fontSize: 12.5, color: AppColors.textSecondary)),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    StepperControl(
                      valueText: '$_customStepperMl ml',
                      onDecrement: () {
                        if (_customStepperMl > 50) setState(() => _customStepperMl -= 50);
                      },
                      onIncrement: () => setState(() => _customStepperMl += 50),
                      accentColor: AppColors.slateBlue,
                    ),
                    const SizedBox(width: 6),
                    TactilePressable(
                      onTap: () => _logWaterWithFeedback(vm, _customStepperMl, mealContext: 'custom'),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: AppColors.slateBlue,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'log',
                          style: AppTypography.mono(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.onPrimary),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTodayLogsSection(WaterViewModel vm) {
    final logs = vm.todayLogs;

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
              Expanded(
                child: Text('today\'s log', style: AppTypography.headlineSmall, overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: 8),
              Text(
                '${logs.length} logged',
                style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (logs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text('no water logged yet today.', style: AppTypography.mono(fontSize: 13, color: AppColors.textTertiary)),
              ),
            )
          else
            ...logs.map((log) {
              final timeStr = DateFormat('HH:mm').format(log.timestamp);
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: AppColors.slateBlue.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      alignment: Alignment.center,
                      child: Icon(Icons.water_drop_outlined, size: 14, color: AppColors.slateBlue),
                    ),
                    const SizedBox(width: 8),
                    Text(timeStr, style: AppTypography.mono(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slateBlue)),
                    const SizedBox(width: 8),
                    Text('+${log.amountMl}ml', style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        log.mealContext,
                        style: AppTypography.mono(fontSize: 12, color: AppColors.textSecondary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    TactilePressable(
                      scaleFactor: 0.85,
                      onTap: () async {
                        await vm.deleteWaterLog(log.id);
                        if (mounted) {
                          AppFeedback.show(
                            context,
                            message: 'log removed (-${log.amountMl}ml)',
                            accentColor: AppColors.textTertiary,
                          );
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                        child: Icon(Icons.close, size: 14, color: AppColors.textTertiary),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildCadenceSection(WaterViewModel vm) {
    final slots = vm.dynamicCadenceSlots;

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
              Expanded(
                child: Text('schedule', style: AppTypography.headlineSmall, overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: 8),
              Text(
                '${vm.settings.wakeTime} - ${vm.settings.sleepTime}',
                style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'buffer: ${vm.settings.pauseBeforeMealMinutes}m pre-meal · ${vm.settings.pauseAfterMealMinutes}m post-meal',
            style: AppTypography.mono(fontSize: 11.5, color: AppColors.textTertiary),
          ),
          const SizedBox(height: 10),

          // Smart Adaptive Pacing Banner
          if (vm.isBehindPace) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.slateBlueMuted.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.slateBlue.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  const Text('⚡ ', style: TextStyle(fontSize: 14)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ADAPTIVE PACING ACTIVE',
                          style: AppTypography.labelMono.copyWith(
                            color: AppColors.slateBlue,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${vm.remainingTargetMl}ml remaining · recalibrated across ${vm.activeSlotsCount} slots to guarantee 100% daily target fulfillment',
                          style: AppTypography.mono(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Dynamic Cadence Items
          ...slots.map((slot) {
            if (slot.isBuffer) {
              return _buildDigestionBufferRow(slot.bufferLabel ?? 'meal digestion pause');
            }
            return _buildCadenceRow(
              slot.scheduledTime,
              '${slot.recommendedMl}ml',
              slot.label,
              isLogged: slot.isLogged,
              isMissed: slot.isMissed,
              isCatchUp: slot.isCatchUp,
              loggedTime: slot.matchedLog != null ? DateFormat('HH:mm').format(slot.matchedLog!.timestamp) : null,
              isCurrent: slot.isCurrent,
              matchedLog: slot.matchedLog,
              vm: vm,
              onLog: () => _logWaterWithFeedback(vm, slot.recommendedMl, mealContext: slot.label),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildCadenceRow(
    String time,
    String ml,
    String note, {
    bool isLogged = false,
    bool isMissed = false,
    bool isCatchUp = false,
    String? loggedTime,
    bool isCurrent = false,
    VoidCallback? onLog,
    WaterLog? matchedLog,
    WaterViewModel? vm,
  }) {
    final actionWidget = isLogged
        ? Semantics(
            label: 'Unlog $note, $ml at $time',
            button: true,
            child: InkWell(
              onTap: (matchedLog != null && vm != null)
                  ? () async {
                      await vm.deleteWaterLog(matchedLog.id);
                      if (mounted) {
                        AppFeedback.show(
                          context,
                          message: 'unlogged $note (-$ml)',
                          accentColor: AppColors.textTertiary,
                        );
                      }
                    }
                  : null,
              borderRadius: BorderRadius.circular(4),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.slateBlueMuted,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppColors.slateBlue.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check, size: 12, color: AppColors.slateBlue),
                    if (loggedTime != null) ...[
                      const SizedBox(width: 4),
                      Text(loggedTime, style: AppTypography.mono(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.slateBlue)),
                    ],
                  ],
                ),
              ),
            ),
          )
        : isMissed
            ? Semantics(
                label: 'Missed $note, $ml at $time. Tap to log',
                button: true,
                child: TactilePressable(
                  onTap: onLog,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      'missed',
                      style: AppTypography.mono(
                        fontSize: 11,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ),
                ),
              )
            : Semantics(
                label: '${isCatchUp ? "Catch-up" : "Log"} $note, $ml at $time',
                button: true,
                child: TactilePressable(
                  onTap: onLog,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isCurrent ? AppColors.slateBlue : AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: isCurrent ? AppColors.slateBlue : AppColors.border),
                    ),
                    child: Text(
                      isCatchUp ? 'catch-up' : 'log',
                      style: AppTypography.mono(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: isCurrent ? AppColors.background : AppColors.slateBlue,
                      ),
                    ),
                  ),
                ),
              );

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: isCurrent
            ? AppColors.slateBlueMuted.withValues(alpha: 0.25)
            : (isMissed ? AppColors.surface.withValues(alpha: 0.5) : AppColors.surfaceElevated),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isCurrent ? AppColors.slateBlue : AppColors.border.withValues(alpha: isMissed ? 0.3 : 0.6),
          width: isCurrent ? 1.5 : 1,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(1.0);
          final isCompact = constraints.maxWidth < 260 || textScale > 1.45;

          final timeAndAmount = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                time,
                style: AppTypography.mono(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isCurrent
                      ? AppColors.slateBlue
                      : (isMissed ? AppColors.textTertiary : AppColors.textSecondary),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                isCatchUp ? '$ml ⚡' : ml,
                style: AppTypography.mono(
                  fontSize: 12,
                  fontWeight: isCatchUp ? FontWeight.w700 : FontWeight.w400,
                  color: isCurrent
                      ? AppColors.slateBlue
                      : (isCatchUp ? AppColors.slateBlue : AppColors.textTertiary),
                ),
              ),
            ],
          );

          final noteText = Text(
            note,
            style: AppTypography.mono(
              fontSize: 12,
              fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w400,
              color: isCurrent
                  ? AppColors.textPrimary
                  : (isMissed ? AppColors.textTertiary : AppColors.textSecondary),
            ),
            overflow: TextOverflow.ellipsis,
          );

          if (isCompact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    timeAndAmount,
                    actionWidget,
                  ],
                ),
                const SizedBox(height: 4),
                noteText,
              ],
            );
          }

          return Row(
            children: [
              timeAndAmount,
              const SizedBox(width: 6),
              Expanded(child: noteText),
              const SizedBox(width: 6),
              actionWidget,
            ],
          );
        },
      ),
    );
  }

  Widget _buildDigestionBufferRow(String note) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.pause_circle_outline, size: 13, color: AppColors.textTertiary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              note,
              style: AppTypography.mono(fontSize: 11.5, color: AppColors.textTertiary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyAuditChart(WaterViewModel vm) {
    final points = vm.weeklyPoints;
    final maxMl = vm.settings.effectiveDailyTargetMl > 0 ? (vm.settings.effectiveDailyTargetMl * 1.25) : 3000.0;
    final avgMl = vm.weeklyAverageMl.round();
    final chartSummary = points.isEmpty
        ? '7-day water intake chart, no intake history yet'
        : '7-day water intake chart, average $avgMl ml per day';

    return Semantics(
      container: true,
      label: chartSummary,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text('7-day trend', style: AppTypography.headlineSmall, overflow: TextOverflow.ellipsis),
                ),
                const SizedBox(width: 8),
                Text(
                  'avg $avgMl ml/d',
                  style: AppTypography.mono(fontSize: 11, color: AppColors.slateBlue),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (points.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text('no intake history yet',
                      style: AppTypography.mono(fontSize: 11, color: AppColors.textTertiary)),
                ),
              )
            else
              SizedBox(
                height: 135,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: points.map((p) {
                    final barFraction = (p.totalMl / maxMl).clamp(0.08, 1.0);
                    final isHighlight = p.isToday;

                    return Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${(p.totalMl / 1000).toStringAsFixed(1)}k',
                              style: AppTypography.mono(
                                fontSize: 9,
                                color: isHighlight ? AppColors.slateBlue : AppColors.textTertiary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: FractionallySizedBox(
                                heightFactor: barFraction,
                                child: Container(
                                  width: 20,
                                  decoration: BoxDecoration(
                                    color: isHighlight ? AppColors.slateBlue : AppColors.surfaceElevated,
                                    borderRadius: BorderRadius.circular(2),
                                    border: Border.all(
                                      color: isHighlight ? AppColors.slateBlue : AppColors.border,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              p.dayLabel,
                              style: AppTypography.mono(
                                fontSize: 10,
                                fontWeight: isHighlight ? FontWeight.w700 : FontWeight.w400,
                                color: isHighlight ? AppColors.textPrimary : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPresetBtn(String label, VoidCallback onTap) {
    return Expanded(
      child: TactilePressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: AppColors.border),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppTypography.mono(fontSize: 11, color: AppColors.textPrimary),
          ),
        ),
      ),
    );
  }
}
