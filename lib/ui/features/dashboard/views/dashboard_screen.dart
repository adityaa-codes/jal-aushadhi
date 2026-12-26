import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../../../domain/models/dose_log.dart';
import '../../../../domain/models/medicine.dart';
import '../../../../domain/utils/meal_anchor.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../../../core/widgets/icon_tile_badge.dart';
import '../../../core/widgets/medicine_format_icon.dart';
import '../../../core/widgets/progress_ring.dart';
import '../../medicine/views/add_medicine_modal.dart';
import '../../partner/view_models/partner_view_model.dart';
import '../view_models/dashboard_view_model.dart';
import 'widgets/dashboard_header.dart';
import 'widgets/dashboard_water_card.dart';
import 'widgets/partner_peace_of_mind_view.dart';

/// Calm v2 `today` screen: radial summary ring, vessel water row, grouped dose windows,
/// inline refill strip, skip-reason & snooze-loop toasts, and optional inline partner view.
class DashboardScreen extends StatefulWidget {
  final DashboardViewModel viewModel;
  final VoidCallback onNavigateToMeds;
  final VoidCallback onNavigateToWater;
  final PartnerViewModel? partnerVm;

  const DashboardScreen({
    super.key,
    required this.viewModel,
    required this.onNavigateToMeds,
    required this.onNavigateToWater,
    this.partnerVm,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final Set<DoseWindow> _expandedCompletedWindows = {};

  @override
  void initState() {
    super.initState();
    if (!widget.viewModel.hasLoaded && !widget.viewModel.isLoading) {
      widget.viewModel.loadDashboard();
    }
  }

  Future<void> _handleDoseAction(
    DashboardViewModel vm,
    Medicine med,
    String action,
  ) async {
    final log = await vm.toggleDose(med, action);
    if (!mounted) return;
    final colors = AppColors.of(context);

    if (action == 'taken') {
      AppFeedback.show(
        context,
        message: log != null ? 'took ${med.name.toLowerCase()}' : 'cleared ${med.name.toLowerCase()}',
        icon: log != null ? Icons.check_rounded : Icons.undo_rounded,
        accentColor: log != null ? colors.sage : colors.textSecondary,
        haptic: log != null ? FeedbackHaptic.success : FeedbackHaptic.selection,
        actionLabel: log != null ? 'undo' : null,
        onAction: log != null
            ? () => vm.deleteDoseLogById(log.id)
            : null,
      );
      return;
    }

    if (action == 'skip') {
      if (log == null) {
        AppFeedback.show(
          context,
          message: 'cleared ${med.name.toLowerCase()}',
          haptic: FeedbackHaptic.selection,
        );
        return;
      }
      AppFeedback.show(
        context,
        message: 'skipped ${med.name.toLowerCase()} · optional reason',
        icon: Icons.skip_next_rounded,
        accentColor: colors.textSecondary,
        haptic: FeedbackHaptic.selection,
        actionLabel: 'undo',
        onAction: () => vm.deleteDoseLogById(log.id),
        chips: ['ran out', 'side effect', 'doctor advised']
            .map(
              (reason) => FeedbackChipAction(
                label: reason,
                onTap: () => vm.updateDoseNote(log.id, reason),
              ),
            )
            .toList(),
      );
      return;
    }

    if (action == 'snooze') {
      final snoozeCount = await vm.getRecentSnoozeCount(med.id);
      if (!mounted) return;
      if (snoozeCount >= 3) {
        AppFeedback.show(
          context,
          message: 'snoozed ${snoozeCount}x this week · move +30m?',
          icon: Icons.snooze_rounded,
          accentColor: colors.alertAmber,
          haptic: FeedbackHaptic.selection,
          actionLabel: 'move',
          onAction: () async {
            final updated = await vm.shiftMedicineTime(med, deltaMinutes: 30);
            if (!mounted) return;
            AppFeedback.show(
              context,
              message: 'moved ${med.name.toLowerCase()} to ${updated.scheduledTime}',
              icon: Icons.schedule_rounded,
              accentColor: colors.sage,
            );
          },
          secondaryActionLabel: 'keep',
          onSecondaryAction: () {},
        );
      } else {
        AppFeedback.show(
          context,
          message: 'snoozed ${med.name.toLowerCase()} for 30m',
          icon: Icons.snooze_rounded,
          accentColor: colors.alertAmber,
          haptic: FeedbackHaptic.selection,
          actionLabel: log != null ? 'undo' : null,
          onAction: log != null ? () => vm.deleteDoseLogById(log.id) : null,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final listenable = widget.partnerVm != null
        ? Listenable.merge([widget.viewModel, widget.partnerVm!, widget.partnerVm!.contextController])
        : widget.viewModel;

    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        final vm = widget.viewModel;
        final partnerVm = widget.partnerVm;
        final activePartner = partnerVm?.contextController.activePartner;
        final colors = AppColors.of(context);
        final nowFormatted =
            DateFormat('E, MMM d').format(DateTime.now()).toLowerCase();

        return Scaffold(
          body: SafeArea(
            child: RefreshIndicator(
              color: colors.slateBlue,
              backgroundColor: colors.surface,
              onRefresh: () async {
                await vm.loadDashboard();
                if (activePartner != null && partnerVm != null) {
                  await partnerVm.syncNow();
                }
              },
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                children: [
                  DashboardHeader(
                    dateString: nowFormatted,
                    viewModel: vm,
                    partnerContext: partnerVm?.contextController,
                    activeIncomingLinks: partnerVm?.activeIncomingLinks ?? const [],
                  ),
                  const SizedBox(height: 14),
                  if (vm.errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.alertRedMuted,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        vm.errorMessage!.toLowerCase(),
                        style: AppTypography.bodySmall.copyWith(color: colors.alertRed),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (activePartner != null && partnerVm != null)
                    PartnerPeaceOfMindView(
                      partnerVm: partnerVm,
                      link: activePartner,
                      graceMinutes: vm.settings.partnerGraceMinutes,
                    )
                  else ...[
                    _TodayProgressSummaryCard(
                      vm: vm,
                      onRefill: (med) async {
                        final count = med.effectiveRefillSize;
                        await vm.refillMedicine(med, count);
                        if (!context.mounted) return;
                        AppFeedback.show(
                          context,
                          message: 'refilled ${med.name.toLowerCase()} +$count',
                          icon: Icons.inventory_2_outlined,
                          accentColor: colors.sage,
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    DashboardWaterCard(
                      viewModel: vm,
                      onOpenWater: widget.onNavigateToWater,
                    ),
                    const SizedBox(height: 14),
                    _buildGroupedWindows(vm, colors),
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGroupedWindows(DashboardViewModel vm, AppColorTokens colors) {
    if (vm.allMeds.isEmpty) {
      return _EmptyTodayMedsCard(
        onAddFirst: () {
          AddMedicineModal.show(
            context,
            userSettings: vm.settings,
            onSave: (med) async {
              await vm.addMedicine(med);
              if (!mounted) return;
              AppFeedback.show(
                context,
                message: 'added ${med.name.toLowerCase()}',
                icon: Icons.check_rounded,
                accentColor: colors.sage,
              );
            },
          );
        },
      );
    }

    if (vm.upcomingMeds.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            IconTileBadge(
              icon: Icons.event_available_rounded,
              color: colors.sage,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'no doses due today',
                style: AppTypography.bodyMedium.copyWith(color: colors.textSecondary),
              ),
            ),
            FocusableSurface(
              semanticLabel: 'open meds',
              onTap: widget.onNavigateToMeds,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text(
                'meds →',
                style: AppTypography.sans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colors.sage,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final grouped = vm.groupedTodayMeds;
    final children = <Widget>[];
    for (final window in DoseWindow.values) {
      final meds = grouped[window]!;
      if (meds.isEmpty) continue;
      final pending = meds.where((m) {
        final log = vm.getTodayDoseStatus(m.id);
        return log == null || log.action.toLowerCase() == 'snooze';
      }).toList();
      final isAllDone = pending.isEmpty;
      final isExpanded = !isAllDone || _expandedCompletedWindows.contains(window);

      children.add(
        _DoseWindowCard(
          window: window,
          meds: meds,
          pendingMeds: pending,
          isAllDone: isAllDone,
          isExpanded: isExpanded,
          vm: vm,
          onToggleExpand: () {
            setState(() {
              if (_expandedCompletedWindows.contains(window)) {
                _expandedCompletedWindows.remove(window);
              } else {
                _expandedCompletedWindows.add(window);
              }
            });
          },
          onTakeAll: () async {
            final ids = await vm.takeAllInWindow(pending);
            if (!mounted) return;
            AppFeedback.show(
              context,
              message: 'took ${ids.length} ${window.label} doses',
              icon: Icons.done_all_rounded,
              accentColor: colors.sage,
              actionLabel: 'undo',
              onAction: () => vm.undoDoseLogs(ids),
            );
          },
          onAction: (med, action) => _handleDoseAction(vm, med, action),
        ),
      );
      children.add(const SizedBox(height: 10));
    }

    return Column(children: children);
  }
}

class _TodayProgressSummaryCard extends StatelessWidget {
  final DashboardViewModel vm;
  final ValueChanged<Medicine> onRefill;

  const _TodayProgressSummaryCard({
    required this.vm,
    required this.onRefill,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final total = vm.upcomingMeds.length;
    final taken = vm.takenScheduledCount;
    final progress = total > 0 ? taken / total : 0.0;
    final lowStock = vm.activeLowStockMedicines;

    final summaryTitle = total == 0
        ? 'no doses scheduled'
        : (taken >= total ? 'all doses done today' : '${total - taken} left today');
    final summarySub = total == 0
        ? 'add medicines anytime in meds'
        : '$taken taken · ${vm.todayWaterMl} ml water';
    final ringText = total > 0 ? '$taken/$total' : '0';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            children: [
              ProgressRing(
                progress: progress,
                size: 52,
                strokeWidth: 4.5,
                color: colors.sage,
                child: Text(
                  ringText,
                  key: ValueKey<String>(ringText),
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedSwitcher(
                      duration: AppMotion.durationOf(context, AppMotion.fast),
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [...previous, ?current],
                      ),
                      child: Text(
                        summaryTitle,
                        key: ValueKey<String>(summaryTitle),
                        style: AppTypography.headlineSmall.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    AnimatedSwitcher(
                      duration: AppMotion.durationOf(context, AppMotion.fast),
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [...previous, ?current],
                      ),
                      child: Text(
                        summarySub,
                        key: ValueKey<String>(summarySub),
                        style: AppTypography.mono(
                          fontSize: 11.5,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          AnimatedSize(
            duration: AppMotion.durationOf(context, AppMotion.medium),
            curve: AppMotion.curve,
            alignment: Alignment.topCenter,
            child: lowStock.isEmpty
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Container(
                      key: ValueKey<String>('low-${lowStock.first.id}'),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: colors.alertAmberMuted,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.inventory_2_outlined,
                            size: 15,
                            color: colors.alertAmber,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              'low · ${lowStock.first.name.toLowerCase()} ${lowStock.first.currentStock} left',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.sans(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: colors.alertAmber,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          FocusableSurface(
                            semanticLabel:
                                'refill ${lowStock.first.name} plus ${lowStock.first.effectiveRefillSize}',
                            minHeight: 28,
                            scaleFactor: 0.94,
                            borderRadius: BorderRadius.circular(999),
                            decoration: BoxDecoration(
                              color: colors.alertAmber.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            onTap: () => onRefill(lowStock.first),
                            child: Text(
                              '+${lowStock.first.effectiveRefillSize}',
                              style: AppTypography.mono(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: colors.alertAmber,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _DoseWindowCard extends StatelessWidget {
  final DoseWindow window;
  final List<Medicine> meds;
  final List<Medicine> pendingMeds;
  final bool isAllDone;
  final bool isExpanded;
  final DashboardViewModel vm;
  final VoidCallback onToggleExpand;
  final VoidCallback onTakeAll;
  final void Function(Medicine med, String action) onAction;

  const _DoseWindowCard({
    required this.window,
    required this.meds,
    required this.pendingMeds,
    required this.isAllDone,
    required this.isExpanded,
    required this.vm,
    required this.onToggleExpand,
    required this.onTakeAll,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final (icon, accent) = switch (window) {
      DoseWindow.morning => (Icons.wb_twilight_rounded, colors.alertAmber),
      DoseWindow.afternoon => (Icons.wb_sunny_rounded, colors.slateBlue),
      DoseWindow.evening => (Icons.nights_stay_rounded, colors.sage),
    };
    final doneCount = meds.length - pendingMeds.length;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          FocusableSurface(
            semanticLabel: '${window.label} window $doneCount of ${meds.length}',
            onTap: isAllDone ? onToggleExpand : null,
            child: Row(
              children: [
                IconTileBadge(
                  icon: isAllDone ? Icons.check_rounded : icon,
                  color: isAllDone ? colors.sage : accent,
                  backgroundColor: (isAllDone ? colors.sage : accent)
                      .withValues(alpha: 0.14),
                  size: 30,
                  iconSize: 16,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    window.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.headlineSmall.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                AnimatedSwitcher(
                  duration: AppMotion.durationOf(context, AppMotion.fast),
                  child: isAllDone && !isExpanded
                      ? Row(
                          key: const ValueKey<String>('dots'),
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(
                            meds.length.clamp(0, 6),
                            (_) => Container(
                              width: 6,
                              height: 6,
                              margin: const EdgeInsets.only(right: 4),
                              decoration: BoxDecoration(
                                color: colors.sage,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        )
                      : Text(
                          '$doneCount/${meds.length}',
                          key: ValueKey<String>('$doneCount/${meds.length}'),
                          style: AppTypography.mono(
                            fontSize: 11.5,
                            color: colors.textTertiary,
                          ),
                        ),
                ),
                AnimatedSwitcher(
                  duration: AppMotion.durationOf(context, AppMotion.fast),
                  child: !isAllDone && pendingMeds.length >= 2
                      ? Padding(
                          key: ValueKey<String>('all-${pendingMeds.length}'),
                          padding: const EdgeInsets.only(left: 8),
                          child: FocusableSurface(
                            semanticLabel:
                                'take all ${pendingMeds.length} ${window.label} doses',
                            minHeight: 30,
                            scaleFactor: 0.94,
                            borderRadius: BorderRadius.circular(999),
                            decoration: BoxDecoration(
                              color: colors.sageMuted,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            onTap: onTakeAll,
                            child: Text(
                              'take all ${pendingMeds.length}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.sans(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: colors.sage,
                              ),
                            ),
                          ),
                        )
                      : isAllDone
                          ? Padding(
                              key: const ValueKey<String>('chevron'),
                              padding: const EdgeInsets.only(left: 4),
                              child: AnimatedRotation(
                                turns: isExpanded ? 0.5 : 0.0,
                                duration: AppMotion.durationOf(context, AppMotion.fast),
                                curve: AppMotion.curve,
                                child: Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: colors.textTertiary,
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: AppMotion.durationOf(context, AppMotion.medium),
            curve: AppMotion.curve,
            alignment: Alignment.topCenter,
            child: !isExpanded
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      children: [
                        for (int i = 0; i < meds.length; i++) ...[
                          if (i > 0)
                            Divider(
                              height: 12,
                              color: colors.textPrimary.withValues(alpha: 0.06),
                            ),
                          _CompactDoseRow(
                            medicine: meds[i],
                            status: vm.getTodayDoseStatus(meds[i].id),
                            onAction: (action) => onAction(meds[i], action),
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _CompactDoseRow extends StatelessWidget {
  final Medicine medicine;
  final DoseLog? status;
  final ValueChanged<String> onAction;

  const _CompactDoseRow({
    required this.medicine,
    required this.status,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final action = status?.action.toLowerCase();
    final isTaken = action == 'taken';
    final isSkipped = action == 'skip';
    final isSnoozed = action == 'snooze';
    final isLargeText = MediaQuery.textScalerOf(context).scale(1.0) > 1.35;

    final infoRow = Row(
      children: [
        MedicineFormatIcon(
          format: medicine.format,
          isUrgent: medicine.isCritical && !isTaken,
          isMuted: isTaken || isSkipped,
          size: 32,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: AnimatedDefaultTextStyle(
                      duration: AppMotion.durationOf(context, AppMotion.fast),
                      curve: AppMotion.curve,
                      style: AppTypography.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: (isTaken || isSkipped)
                            ? colors.textSecondary
                            : colors.textPrimary,
                        decoration: isTaken ? TextDecoration.lineThrough : null,
                      ),
                      child: Text(
                        medicine.name.toLowerCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (medicine.isCritical && !isTaken) ...[
                    const SizedBox(width: 5),
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: colors.alertRed,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 1),
              Text(
                '${medicine.dosage} ${medicine.unit} · ${medicine.scheduledTime} · ${medicine.foodTiming.toLowerCase()}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.mono(
                  fontSize: 11,
                  color: isSnoozed ? colors.alertAmber : colors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final controls = AnimatedSwitcher(
      duration: AppMotion.durationOf(context, AppMotion.fast),
      switchInCurve: AppMotion.popCurve,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.88, end: 1.0).animate(anim),
          child: child,
        ),
      ),
      child: isTaken
          ? FocusableSurface(
              key: const ValueKey<String>('done'),
              semanticLabel: 'undo ${medicine.name}',
              minHeight: 32,
              scaleFactor: 0.94,
              borderRadius: BorderRadius.circular(999),
              decoration: BoxDecoration(
                color: colors.sageMuted,
                borderRadius: BorderRadius.circular(999),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              onTap: () => onAction('taken'),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_rounded, size: 13, color: colors.sage),
                  const SizedBox(width: 3),
                  Text(
                    'done',
                    style: AppTypography.sans(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: colors.sage,
                    ),
                  ),
                ],
              ),
            )
          : Wrap(
              key: const ValueKey<String>('actions'),
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  tooltip: 'snooze ${medicine.name} 30m',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  padding: EdgeInsets.zero,
                  onPressed: () => onAction('snooze'),
                  icon: Icon(
                    Icons.snooze_rounded,
                    size: 17,
                    color: isSnoozed ? colors.alertAmber : colors.textTertiary,
                  ),
                ),
                IconButton(
                  tooltip: 'skip ${medicine.name}',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  padding: EdgeInsets.zero,
                  onPressed: () => onAction('skip'),
                  icon: Icon(
                    Icons.skip_next_rounded,
                    size: 18,
                    color: isSkipped ? colors.textPrimary : colors.textTertiary,
                  ),
                ),
                FocusableSurface(
                  semanticLabel: 'take ${medicine.name}',
                  minHeight: 32,
                  scaleFactor: 0.93,
                  borderRadius: BorderRadius.circular(999),
                  decoration: BoxDecoration(
                    color: colors.sage,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                  onTap: () => onAction('taken'),
                  child: Text(
                    'take',
                    style: AppTypography.sans(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.onPrimary,
                    ),
                  ),
                ),
              ],
            ),
    );

    if (isLargeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          infoRow,
          const SizedBox(height: 4),
          Align(alignment: Alignment.centerRight, child: controls),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: infoRow),
        const SizedBox(width: 4),
        controls,
      ],
    );
  }
}

class _EmptyTodayMedsCard extends StatelessWidget {
  final VoidCallback onAddFirst;

  const _EmptyTodayMedsCard({required this.onAddFirst});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          IconTileBadge(
            icon: Icons.medication_rounded,
            color: colors.sage,
            size: 46,
            iconSize: 22,
          ),
          const SizedBox(height: 12),
          Text(
            'no medicines yet',
            style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            'add a medicine to group doses around your meals',
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.sage,
              foregroundColor: colors.onPrimary,
              elevation: 0,
              minimumSize: const Size(48, 40),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: onAddFirst,
            icon: const Icon(Icons.add_rounded, size: 17),
            label: Text(
              'add medicine',
              style: AppTypography.sans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.onPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
