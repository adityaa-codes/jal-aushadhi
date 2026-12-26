import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/custom_water_dialog.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../../../core/widgets/icon_tile_badge.dart';
import '../../../core/widgets/water_vessel_gauge.dart';
import '../view_models/water_view_model.dart';
import 'water_goal_schedule_screen.dart';

/// Calm v2 `water` screen: hero glass vessel with ticks & bubbles, personal containers
/// (hold to edit size), zero-guilt pacing hint, meal pause dividers, and 1-tap slot logging.
class WaterHubScreen extends StatefulWidget {
  final WaterViewModel viewModel;

  const WaterHubScreen({super.key, required this.viewModel});

  @override
  State<WaterHubScreen> createState() => _WaterHubScreenState();
}

class _WaterHubScreenState extends State<WaterHubScreen> {
  @override
  void initState() {
    super.initState();
    if (!widget.viewModel.hasLoaded && !widget.viewModel.isLoading) {
      widget.viewModel.loadWaterData();
    }
  }

  Future<void> _logWater(
    WaterViewModel vm,
    int amount, {
    String mealContext = 'interval',
    DateTime? timestamp,
  }) async {
    if (amount <= 0) return;
    final logTime = timestamp ?? DateTime.now();
    final log = await vm.logWater(
      amount,
      mealContext: mealContext,
      timestamp: logTime,
    );
    if (log == null || !mounted) return;
    final colors = AppColors.of(context);
    AppFeedback.show(
      context,
      message: '+$amount ml at ${DateFormat('HH:mm').format(logTime)}',
      icon: Icons.water_drop_rounded,
      actionLabel: 'undo',
      accentColor: colors.slateBlue,
      onAction: () async {
        await vm.deleteWaterLog(log.id);
        if (mounted) {
          AppFeedback.show(
            context,
            message: 'removed -$amount ml',
            haptic: FeedbackHaptic.selection,
          );
        }
      },
    );
  }

  Future<void> _editContainerSize(
    WaterViewModel vm,
    String keyName,
    String label,
    int currentMl,
  ) async {
    final colors = AppColors.of(context);
    var value = currentMl;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, setDialogState) => AlertDialog(
          backgroundColor: colors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            '$label size',
            style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
          ),
          content: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: () => setDialogState(() => value = (value - 25).clamp(50, 1500)),
                icon: Icon(Icons.remove_circle_outline_rounded, color: colors.textSecondary),
              ),
              SizedBox(
                width: 90,
                child: Text(
                  '$value ml',
                  textAlign: TextAlign.center,
                  style: AppTypography.mono(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: colors.slateBlue,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => setDialogState(() => value = (value + 25).clamp(50, 1500)),
                icon: Icon(Icons.add_circle_outline_rounded, color: colors.slateBlue),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('cancel', style: AppTypography.sans(color: colors.textSecondary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.slateBlue,
                foregroundColor: colors.onPrimary,
                elevation: 0,
              ),
              onPressed: () async {
                final s = vm.settings;
                final next = switch (keyName) {
                  'small' => s.copyWith(waterContainerSmallMl: value, primaryWaterContainer: 'small'),
                  'large' => s.copyWith(waterContainerLargeMl: value, primaryWaterContainer: 'large'),
                  _ => s.copyWith(waterContainerMediumMl: value, primaryWaterContainer: 'medium'),
                };
                Navigator.pop(ctx);
                await vm.saveSettings(next);
              },
              child: Text('save', style: AppTypography.sans(color: colors.onPrimary)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final s = vm.settings;
        final colors = AppColors.of(context);
        final percentage = (vm.progressFraction * 100).round();
        final slots = vm.dynamicCadenceSlots;
        final formatter = NumberFormat('#,###');
        final pacing = vm.remainingMl <= 0
            ? 'goal reached today'
            : '${formatter.format(vm.remainingMl)} ml left · calm pace';

        return Scaffold(
          body: SafeArea(
            child: RefreshIndicator(
              color: colors.slateBlue,
              backgroundColor: colors.surface,
              onRefresh: vm.loadWaterData,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                'water',
                                style: AppTypography.headlineMedium.copyWith(
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            Text(
                              pacing,
                              style: AppTypography.mono(
                                fontSize: 11.5,
                                color: colors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'goal and schedule',
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        padding: EdgeInsets.zero,
                        onPressed: () {
                          Navigator.push<void>(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => WaterGoalScheduleScreen(viewModel: vm),
                            ),
                          );
                        },
                        icon: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.tune_rounded,
                            size: 17,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Hero water vessel card.
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      children: [
                        WaterVesselGauge(
                          progress: vm.progressFraction,
                          width: 116,
                          height: 132,
                          showTicks: true,
                          showBubbles: true,
                          centerLabel: '$percentage%',
                        ),
                        const SizedBox(height: 14),
                        TweenAnimationBuilder<int>(
                          tween: IntTween(
                            begin: vm.todayTotalMl,
                            end: vm.todayTotalMl,
                          ),
                          duration: AppMotion.durationOf(context, AppMotion.fill),
                          curve: AppMotion.curve,
                          builder: (context, ml, _) => Text(
                            '${formatter.format(ml)} / ${formatter.format(vm.targetMl)} ml',
                            style: AppTypography.mono(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        // Personal container buttons (hold to edit).
                        Row(
                          children: [
                            _ContainerPill(
                              icon: Icons.local_cafe_outlined,
                              label: 'mug',
                              ml: s.waterContainerSmallMl,
                              isPrimary: s.primaryWaterContainer == 'small',
                              onTap: () => _logWater(
                                vm,
                                s.waterContainerSmallMl,
                                mealContext: 'mug',
                              ),
                              onLongPress: () => _editContainerSize(
                                vm,
                                'small',
                                'mug',
                                s.waterContainerSmallMl,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _ContainerPill(
                              icon: Icons.water_drop_rounded,
                              label: 'glass',
                              ml: s.waterContainerMediumMl,
                              isPrimary: s.primaryWaterContainer == 'medium',
                              onTap: () => _logWater(
                                vm,
                                s.waterContainerMediumMl,
                                mealContext: 'glass',
                              ),
                              onLongPress: () => _editContainerSize(
                                vm,
                                'medium',
                                'glass',
                                s.waterContainerMediumMl,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _ContainerPill(
                              icon: Icons.sports_bar_outlined,
                              label: 'bottle',
                              ml: s.waterContainerLargeMl,
                              isPrimary: s.primaryWaterContainer == 'large',
                              onTap: () => _logWater(
                                vm,
                                s.waterContainerLargeMl,
                                mealContext: 'bottle',
                              ),
                              onLongPress: () => _editContainerSize(
                                vm,
                                'large',
                                'bottle',
                                s.waterContainerLargeMl,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FocusableSurface(
                                semanticLabel: 'log custom water amount',
                                shrinkWrap: false,
                                borderRadius: BorderRadius.circular(12),
                                decoration: BoxDecoration(
                                  color: colors.surfaceElevated,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                onTap: () {
                                  showCustomWaterDialog(
                                    context,
                                    onConfirm: (amount, logDate, _) => _logWater(
                                      vm,
                                      amount,
                                      mealContext: 'custom',
                                      timestamp: logDate,
                                    ),
                                  );
                                },
                                child: Column(
                                  children: [
                                    Icon(Icons.add_rounded, size: 17, color: colors.textSecondary),
                                    const SizedBox(height: 3),
                                    Text(
                                      'custom',
                                      style: AppTypography.sans(
                                        fontSize: 11,
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Meal-aware rhythm slots (1-tap log even for past slots, zero dialog!).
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
                                'today rhythm',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.headlineSmall.copyWith(
                                  fontSize: 14,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'hold cup to edit',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                                style: AppTypography.sans(
                                  fontSize: 11,
                                  color: colors.textTertiary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (slots.isEmpty)
                          Text(
                            'adjust wake and sleep times in goal & schedule',
                            style: AppTypography.bodySmall.copyWith(
                              color: colors.textSecondary,
                            ),
                          )
                        else
                          ...slots.map((slot) {
                            if (slot.isBuffer) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  children: [
                                  Expanded(
                                    child: Divider(
                                      color: colors.alertAmber.withValues(alpha: 0.28),
                                    ),
                                  ),
                                  Flexible(
                                    flex: 4,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 8),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.restaurant_rounded,
                                            size: 12,
                                            color: colors.alertAmber,
                                          ),
                                          const SizedBox(width: 4),
                                          Flexible(
                                            child: Text(
                                              (slot.bufferLabel ?? slot.label)
                                                  .toLowerCase()
                                                  .replaceAll(' digestion pause', ' pause'),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTypography.mono(
                                                fontSize: 10.5,
                                                color: colors.alertAmber,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Divider(
                                      color: colors.alertAmber.withValues(alpha: 0.28),
                                    ),
                                  ),
                                  ],
                                ),
                              );
                            }

                            final logged = slot.isLogged;
                            final matchedLog = slot.matchedLog;
                            final actionMl = slot.recommendedMl > 0
                                ? slot.recommendedMl
                                : (slot.baselineMl > 0
                                    ? slot.baselineMl
                                    : s.waterContainerMediumMl);
                            final isMissed = slot.isMissed && !logged;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                children: [
                                  IconTileBadge(
                                    icon: logged
                                        ? Icons.check_rounded
                                        : Icons.water_drop_outlined,
                                    color: logged
                                        ? colors.sage
                                        : (isMissed
                                            ? colors.textTertiary
                                            : colors.slateBlue),
                                    size: 30,
                                    iconSize: 15,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          slot.label.toLowerCase(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.bodySmall.copyWith(
                                            fontWeight: FontWeight.w600,
                                            color: logged || isMissed
                                                ? colors.textSecondary
                                                : colors.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          isMissed
                                              ? '${slot.scheduledTime} · earlier'
                                              : '${slot.scheduledTime} · $actionMl ml',
                                          style: AppTypography.mono(
                                            fontSize: 11,
                                            color: colors.textTertiary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  AnimatedSwitcher(
                                    duration: AppMotion.durationOf(
                                      context,
                                      AppMotion.fast,
                                    ),
                                    switchInCurve: AppMotion.popCurve,
                                    transitionBuilder: (child, anim) =>
                                        FadeTransition(
                                      opacity: anim,
                                      child: ScaleTransition(
                                        scale: Tween<double>(
                                          begin: 0.88,
                                          end: 1.0,
                                        ).animate(anim),
                                        child: child,
                                      ),
                                    ),
                                    child: FocusableSurface(
                                      key: ValueKey<bool>(logged),
                                      semanticLabel: logged
                                          ? 'undo ${slot.label}'
                                          : 'log $actionMl ml for ${slot.label}',
                                      scaleFactor: 0.94,
                                      borderRadius: BorderRadius.circular(999),
                                      decoration: BoxDecoration(
                                        color: logged
                                            ? colors.sageMuted
                                            : (isMissed
                                                ? colors.surfaceElevated
                                                : colors.slateBlueMuted),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 6,
                                      ),
                                      onTap: () {
                                        if (logged && matchedLog != null) {
                                          vm.deleteWaterLog(matchedLog.id);
                                        } else {
                                          _logWater(
                                            vm,
                                            actionMl,
                                            mealContext: slot.label,
                                            timestamp: slot.scheduledAt,
                                          );
                                        }
                                      },
                                      child: Text(
                                        logged ? 'done' : '+$actionMl',
                                        style: AppTypography.mono(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: logged
                                              ? colors.sage
                                              : (isMissed
                                                  ? colors.textSecondary
                                                  : colors.slateBlue),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ContainerPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final int ml;
  final bool isPrimary;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _ContainerPill({
    required this.icon,
    required this.label,
    required this.ml,
    required this.isPrimary,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Expanded(
      child: FocusableSurface(
        semanticLabel: 'log $label $ml ml. long press to edit size.',
        shrinkWrap: false,
        scaleFactor: 0.94,
        haptic: SurfaceHaptic.tap,
        borderRadius: BorderRadius.circular(12),
        decoration: BoxDecoration(
          color: isPrimary ? colors.slateBlueMuted : colors.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.symmetric(vertical: 9),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          children: [
            Icon(
              icon,
              size: 17,
              color: isPrimary ? colors.slateBlue : colors.textSecondary,
            ),
            const SizedBox(height: 3),
            Text(
              '$ml',
              style: AppTypography.mono(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: isPrimary ? colors.slateBlue : colors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
