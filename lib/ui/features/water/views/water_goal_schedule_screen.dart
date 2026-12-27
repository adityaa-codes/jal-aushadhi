import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../domain/models/domain_bounds.dart';
import '../../../../domain/models/user_settings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/compact_chip.dart';
import '../../../core/widgets/compact_switch.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../../../core/widgets/themed_time_picker.dart';
import '../view_models/water_view_model.dart';

/// Unified v2 `goal & schedule` screen: 7-day trend, dashed `today` bar, weight/activity/calories,
/// custom goal toggle, wake/sleep/meal pickers, and split before/after meal pause controls.
class WaterGoalScheduleScreen extends StatefulWidget {
  final WaterViewModel viewModel;

  const WaterGoalScheduleScreen({super.key, required this.viewModel});

  @override
  State<WaterGoalScheduleScreen> createState() => _WaterGoalScheduleScreenState();
}

class _WaterGoalScheduleScreenState extends State<WaterGoalScheduleScreen> {
  bool _showCalories = false;

  Future<void> _update(UserSettings next) => widget.viewModel.saveSettings(next);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final s = vm.settings;
        final colors = AppColors.of(context);
        final isCustom = s.customTargetWaterMl != null;
        final maxVal = vm.weeklyPoints.fold<int>(
          s.effectiveDailyTargetMl,
          (m, p) => p.totalMl > m ? p.totalMl : m,
        );

        return Scaffold(
          backgroundColor: colors.background,
          appBar: AppBar(
            title: Text(
              'goal & schedule',
              style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
            ),
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                // 7-day trend chart with dashed today bar.
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'last 7 days',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.sans(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'avg ${vm.weeklyAverageMl.round()} ml',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.mono(
                                fontSize: 11.5,
                                color: colors.slateBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 82,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: List.generate(vm.weeklyPoints.length, (i) {
                            final pt = vm.weeklyPoints[i];
                            final isToday = i == vm.weeklyPoints.length - 1;
                            final hFrac = maxVal > 0
                                ? (pt.totalMl / maxVal).clamp(0.08, 1.0)
                                : 0.08;
                            final met = pt.totalMl >= s.effectiveDailyTargetMl;

                            return Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      child: Align(
                                        alignment: Alignment.bottomCenter,
                                        child: TweenAnimationBuilder<double>(
                                          tween: Tween<double>(
                                            begin: 0.08,
                                            end: hFrac,
                                          ),
                                          duration: AppMotion.durationOf(
                                            context,
                                            AppMotion.fill,
                                          ),
                                          curve: AppMotion.curve,
                                          builder: (context, animatedH, _) =>
                                              FractionallySizedBox(
                                            heightFactor: animatedH,
                                            child: CustomPaint(
                                              painter: isToday
                                                  ? _DashedBarPainter(
                                                      color: colors.slateBlue,
                                                      fill: colors.slateBlueMuted,
                                                    )
                                                  : null,
                                              child: isToday
                                                  ? const SizedBox.expand()
                                                  : Container(
                                                      decoration: BoxDecoration(
                                                        color: met
                                                            ? colors.slateBlue
                                                            : colors.slateBlue
                                                                .withValues(alpha: 0.38),
                                                        borderRadius:
                                                            BorderRadius.circular(5),
                                                      ),
                                                    ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        isToday
                                            ? 'today'
                                            : pt.dayLabel.substring(0, 1).toLowerCase(),
                                        maxLines: 1,
                                        style: AppTypography.mono(
                                          fontSize: 10,
                                          fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                                          color: isToday
                                              ? colors.slateBlue
                                              : colors.textTertiary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Daily goal card.
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'daily goal',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.sans(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              '${NumberFormat('#,###').format(s.effectiveDailyTargetMl)} ml',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.mono(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: colors.slateBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'set your own daily goal',
                              style: AppTypography.bodySmall.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          CompactSwitch(
                            semanticLabel: 'set custom daily water goal',
                            value: isCustom,
                            activeTrackColor: colors.slateBlue,
                            onChanged: (enabled) {
                              if (enabled) {
                                _update(
                                  s.copyWith(
                                    customTargetWaterMl: s.computedDailyTargetMl,
                                  ),
                                );
                              } else {
                                _update(s.copyWith(clearCustomTarget: true));
                              }
                            },
                          ),
                        ],
                      ),
                      AnimatedSize(
                        duration: AppMotion.durationOf(context, AppMotion.medium),
                        curve: AppMotion.curve,
                        alignment: Alignment.topCenter,
                        child: isCustom
                            ? Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: _GoalStepper(
                                  label: 'target',
                                  valueText: '${s.customTargetWaterMl} ml',
                                  onMinus: () => _update(
                                    s.copyWith(
                                      customTargetWaterMl:
                                          ((s.customTargetWaterMl ??
                                                      s.effectiveDailyTargetMl) -
                                                  100)
                                              .clamp(1000, 6000),
                                    ),
                                  ),
                                  onPlus: () => _update(
                                    s.copyWith(
                                      customTargetWaterMl:
                                          ((s.customTargetWaterMl ??
                                                      s.effectiveDailyTargetMl) +
                                                  100)
                                              .clamp(1000, 6000),
                                    ),
                                  ),
                                ),
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 10),
                                  _GoalStepper(
                                    label: 'weight',
                                    valueText: '${s.bodyWeightKg.round()} kg',
                                    onMinus: () => _update(
                                      s.copyWith(
                                        bodyWeightKg:
                                            (s.bodyWeightKg - 1).clamp(30, 200),
                                      ),
                                    ),
                                    onPlus: () => _update(
                                      s.copyWith(
                                        bodyWeightKg:
                                            (s.bodyWeightKg + 1).clamp(30, 200),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 4,
                                    runSpacing: 0,
                                    children:
                                        DomainBounds.validActivityLevels.map((level) {
                                      return CompactChip(
                                        label: level,
                                        isSelected: s.activityLevel == level,
                                        selectedColor: colors.slateBlue,
                                        onTap: () => _update(
                                          s.copyWith(activityLevel: level),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                  const SizedBox(height: 8),
                                  FocusableSurface(
                                    semanticLabel: 'fine-tune with calories',
                                    haptic: SurfaceHaptic.selection,
                                    onTap: () =>
                                        setState(() => _showCalories = !_showCalories),
                                    padding: const EdgeInsets.symmetric(vertical: 4),
                                    child: Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            'fine-tune with calories',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.sans(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: colors.textSecondary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        AnimatedRotation(
                                          turns: _showCalories ? 0.5 : 0.0,
                                          duration: AppMotion.durationOf(
                                            context,
                                            AppMotion.fast,
                                          ),
                                          curve: AppMotion.curve,
                                          child: Icon(
                                            Icons.keyboard_arrow_down_rounded,
                                            size: 16,
                                            color: colors.textTertiary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  AnimatedSize(
                                    duration: AppMotion.durationOf(
                                      context,
                                      AppMotion.medium,
                                    ),
                                    curve: AppMotion.curve,
                                    alignment: Alignment.topCenter,
                                    child: !_showCalories
                                        ? const SizedBox(width: double.infinity, height: 0)
                                        : Padding(
                                            padding: const EdgeInsets.only(top: 6),
                                            child: _GoalStepper(
                                              label: 'daily calories',
                                              valueText: '${s.calorieTarget} kcal',
                                              onMinus: () => _update(
                                                s.copyWith(
                                                  calorieTarget:
                                                      (s.calorieTarget - 100)
                                                          .clamp(1000, 5000),
                                                ),
                                              ),
                                              onPlus: () => _update(
                                                s.copyWith(
                                                  calorieTarget:
                                                      (s.calorieTarget + 100)
                                                          .clamp(1000, 5000),
                                                ),
                                              ),
                                            ),
                                          ),
                                  ),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Wake / sleep / meals card.
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'day & meals',
                        style: AppTypography.sans(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _TimeRow(
                        icon: Icons.wb_sunny_outlined,
                        label: 'wake',
                        value: s.wakeTime,
                        onPick: (t) => _update(s.copyWith(wakeTime: t)),
                      ),
                      _TimeRow(
                        icon: Icons.free_breakfast_outlined,
                        label: 'breakfast',
                        value: s.breakfastTime,
                        onPick: (t) => _update(s.copyWith(breakfastTime: t)),
                      ),
                      _TimeRow(
                        icon: Icons.lunch_dining_outlined,
                        label: 'lunch',
                        value: s.lunchTime,
                        onPick: (t) => _update(s.copyWith(lunchTime: t)),
                      ),
                      _TimeRow(
                        icon: Icons.dinner_dining_outlined,
                        label: 'dinner',
                        value: s.dinnerTime,
                        onPick: (t) => _update(s.copyWith(dinnerTime: t)),
                      ),
                      _TimeRow(
                        icon: Icons.bedtime_outlined,
                        label: 'sleep',
                        value: s.sleepTime,
                        onPick: (t) => _update(s.copyWith(sleepTime: t)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Split before / after meal pause rows.
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'pause around meals',
                        style: AppTypography.sans(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'before meals',
                        style: AppTypography.sans(
                          fontSize: 12,
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
                        runSpacing: 0,
                        children: const [0, 15, 30, 45].map((m) {
                          return CompactChip(
                            label: m == 0 ? 'off' : '${m}m',
                            isSelected: s.pauseBeforeMealMinutes == m,
                            selectedColor: colors.alertAmber,
                            onTap: () async {
                              await _update(s.copyWith(pauseBeforeMealMinutes: m));
                              if (context.mounted) {
                                AppFeedback.showToast(context, 'before meals: ${m}m');
                              }
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'after meals',
                        style: AppTypography.sans(
                          fontSize: 12,
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
                        runSpacing: 0,
                        children: const [15, 30, 45, 60].map((m) {
                          return CompactChip(
                            label: '${m}m',
                            isSelected: s.pauseAfterMealMinutes == m,
                            selectedColor: colors.alertAmber,
                            onTap: () async {
                              await _update(s.copyWith(pauseAfterMealMinutes: m));
                              if (context.mounted) {
                                AppFeedback.showToast(context, 'after meals: ${m}m');
                              }
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _GoalStepper extends StatelessWidget {
  final String label;
  final String valueText;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  const _GoalStepper({
    required this.label,
    required this.valueText,
    required this.onMinus,
    required this.onPlus,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTypography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
        IconButton(
          tooltip: 'decrease $label',
          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
          padding: EdgeInsets.zero,
          onPressed: onMinus,
          icon: Icon(Icons.remove_circle_outline_rounded, size: 19, color: colors.textSecondary),
        ),
        SizedBox(
          width: 78,
          child: Text(
            valueText,
            textAlign: TextAlign.center,
            style: AppTypography.mono(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
        ),
        IconButton(
          tooltip: 'increase $label',
          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
          padding: EdgeInsets.zero,
          onPressed: onPlus,
          icon: Icon(Icons.add_circle_outline_rounded, size: 19, color: colors.slateBlue),
        ),
      ],
    );
  }
}

class _TimeRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final ValueChanged<String> onPick;

  const _TimeRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return FocusableSurface(
      semanticLabel: '$label $value',
      shrinkWrap: false,
      onTap: () => showThemedTimePicker(context, currentHhMm: value, onSelected: onPick),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: colors.textTertiary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodyMedium.copyWith(color: colors.textPrimary),
            ),
          ),
          Text(
            value,
            style: AppTypography.mono(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.slateBlue,
            ),
          ),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right_rounded, size: 16, color: colors.textTertiary),
        ],
      ),
    );
  }
}

class _DashedBarPainter extends CustomPainter {
  final Color color;
  final Color fill;

  const _DashedBarPainter({required this.color, required this.fill});

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(5));
    canvas.drawRRect(rrect, Paint()..color = fill);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  @override
  bool shouldRepaint(covariant _DashedBarPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.fill != fill;
}
