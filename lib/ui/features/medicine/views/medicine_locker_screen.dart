import 'package:material_ui/material_ui.dart';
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
import '../../settings/view_models/settings_view_model.dart';
import '../view_models/medicine_view_model.dart';
import 'add_medicine_modal.dart';
import 'doctor_summary_screen.dart';
import 'medicine_detail_screen.dart';

/// Organized v2 `meds` locker: adherence strip, `low stock` refills, medicines grouped by name
/// under `scheduled`, plus separate `as needed` and `paused` sections.
class MedicineLockerScreen extends StatefulWidget {
  final MedicineViewModel viewModel;
  final SettingsViewModel? settingsVm;

  const MedicineLockerScreen({
    super.key,
    required this.viewModel,
    this.settingsVm,
  });

  @override
  State<MedicineLockerScreen> createState() => _MedicineLockerScreenState();
}

class _MedicineLockerScreenState extends State<MedicineLockerScreen> {
  @override
  void initState() {
    super.initState();
    if (!widget.viewModel.hasLoaded && !widget.viewModel.isLoading) {
      widget.viewModel.loadMedicines();
    }
  }

  Future<void> _openAddModal(MedicineViewModel vm) {
    return MedicineFormModal.show(
      context,
      userSettings: widget.settingsVm?.settings,
      onSave: (med) async {
        await vm.addMedicine(med);
        if (!mounted) return;
        AppFeedback.show(
          context,
          message: 'added ${med.name.toLowerCase()}',
          icon: Icons.check_rounded,
          accentColor: AppColors.of(context).sage,
        );
      },
      onSaveMany: (meds) async {
        for (final med in meds) {
          await vm.addMedicine(med);
        }
        if (!mounted) return;
        AppFeedback.show(
          context,
          message:
              'added ${meds.first.name.toLowerCase()} (${meds.length} schedules)',
          icon: Icons.check_rounded,
          accentColor: AppColors.of(context).sage,
        );
      },
    );
  }

  void _openDetail(MedicineViewModel vm, Medicine med) {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => MedicineDetailScreen(
          medicine: med,
          viewModel: vm,
          userSettings: widget.settingsVm?.settings,
        ),
      ),
    );
  }

  List<_MedicineGroup> _groupMedicines(List<Medicine> meds) {
    final map = <String, List<Medicine>>{};
    for (final med in meds) {
      final key =
          '${med.name.trim().toLowerCase()}|${med.format.toLowerCase()}|${med.dosage.trim().toLowerCase()}|${med.unit.trim().toLowerCase()}|${med.frequency.trim().toLowerCase()}';
      map.putIfAbsent(key, () => []).add(med);
    }
    return map.values.map((items) {
      items.sort((a, b) => a.scheduledTime.compareTo(b.scheduledTime));
      return _MedicineGroup(items: items);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final colors = AppColors.of(context);
        final lowStock = vm.activeLowStockMedicines;

        final scheduled = vm.medicines
            .where((m) => m.isActive && !m.isAsNeeded)
            .toList();
        final asNeeded = vm.medicines
            .where((m) => m.isActive && m.isAsNeeded)
            .toList();
        final paused = vm.medicines.where((m) => !m.isActive).toList();

        final scheduledGroups = _groupMedicines(scheduled);
        final asNeededGroups = _groupMedicines(asNeeded);
        final pausedGroups = _groupMedicines(paused);

        final uniqueActiveCount =
            scheduledGroups.length + asNeededGroups.length;
        final scheduleCount = scheduled.length;
        final summarySubtitle = vm.medicines.isEmpty
            ? '0 active · 0 low'
            : [
                '$uniqueActiveCount ${uniqueActiveCount == 1 ? 'med' : 'meds'}',
                if (scheduleCount > 0) '$scheduleCount scheduled',
                if (lowStock.isNotEmpty) '${lowStock.length} low',
              ].join(' · ');

        final score = vm.adherence['score'] as int?;
        final taken = (vm.adherence['taken'] as int?) ?? 0;
        final skipped = (vm.adherence['skipped'] as int?) ?? 0;
        final snoozed = (vm.adherence['snoozed'] as int?) ?? 0;
        final dueTotal = taken + skipped;

        return Scaffold(
          body: SafeArea(
            child: RefreshIndicator(
              color: colors.sage,
              backgroundColor: colors.surface,
              onRefresh: vm.loadMedicines,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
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
                                'meds',
                                style: AppTypography.headlineMedium.copyWith(
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            Text(
                              summarySubtitle,
                              style: AppTypography.mono(
                                fontSize: 11.5,
                                color: colors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'doctor pdf summary',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () {
                          Navigator.push<void>(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => const DoctorSummaryScreen(),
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
                            Icons.picture_as_pdf_outlined,
                            size: 17,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colors.sage,
                          foregroundColor: colors.onPrimary,
                          elevation: 0,
                          minimumSize: const Size(48, 36),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () => _openAddModal(vm),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: Text(
                          'add',
                          style: AppTypography.sans(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: colors.onPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (vm.medicines.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          IconTileBadge(
                            icon: Icons.medication_rounded,
                            color: colors.sage,
                            size: 44,
                            iconSize: 22,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'no medicines yet',
                            style: AppTypography.headlineSmall.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'tap + add to track doses, stock, and refills',
                            textAlign: TextAlign.center,
                            style: AppTypography.bodySmall.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    // Compact 7-day adherence card.
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          ProgressRing(
                            progress: (score ?? 0) / 100.0,
                            size: 50,
                            strokeWidth: 4.5,
                            color: colors.sage,
                            child: Text(
                              score != null ? '$score%' : '--',
                              key: ValueKey<String>(
                                score != null ? '$score%' : '--',
                              ),
                              style: AppTypography.mono(
                                fontSize: 11.5,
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
                                Text(
                                  'last 7 days · $dueTotal due',
                                  style: AppTypography.headlineSmall.copyWith(
                                    fontSize: 14,
                                    color: colors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 4,
                                  children: [
                                    _DotCount(
                                      color: colors.sage,
                                      text: '$taken taken',
                                    ),
                                    _DotCount(
                                      color: colors.alertAmber,
                                      text: '$snoozed snoozed',
                                    ),
                                    _DotCount(
                                      color: colors.alertRed,
                                      text: '$skipped skipped',
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Low stock section with 1-tap refills.
                    AnimatedSize(
                      duration: AppMotion.durationOf(context, AppMotion.medium),
                      curve: AppMotion.curve,
                      alignment: Alignment.topCenter,
                      child: lowStock.isEmpty
                          ? const SizedBox(width: double.infinity, height: 0)
                          : Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _SectionLabel(
                                    title: 'low stock',
                                    count: lowStock.length,
                                    accent: colors.alertAmber,
                                  ),
                                  const SizedBox(height: 8),
                                  ...lowStock.map(
                                    (med) => Container(
                                      key: ValueKey<String>('low-${med.id}'),
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.alertAmberMuted,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.inventory_2_outlined,
                                            size: 16,
                                            color: colors.alertAmber,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  '${med.name.toLowerCase()} · ${med.currentStock} left',
                                                  style: AppTypography.sans(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: colors.alertAmber,
                                                  ),
                                                ),
                                                Text(
                                                  med.estimatedSupplyLabel
                                                      .toLowerCase(),
                                                  style: AppTypography.mono(
                                                    fontSize: 10.5,
                                                    color: colors.textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          FocusableSurface(
                                            semanticLabel:
                                                'refill ${med.name} plus ${med.effectiveRefillSize}',
                                            minHeight: 30,
                                            scaleFactor: 0.94,
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                            decoration: BoxDecoration(
                                              color: colors.alertAmber
                                                  .withValues(alpha: 0.16),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 5,
                                            ),
                                            onTap: () async {
                                              final add =
                                                  med.effectiveRefillSize;
                                              await vm.refill(med, add);
                                              if (!context.mounted) return;
                                              AppFeedback.show(
                                                context,
                                                message:
                                                    'refilled ${med.name.toLowerCase()} +$add ${packLabelForFormat(med.format)}',
                                                icon: Icons.check_rounded,
                                                accentColor: colors.sage,
                                              );
                                            },
                                            child: Text(
                                              '+${med.effectiveRefillSize} ${packLabelForFormat(med.format)}',
                                              style: AppTypography.mono(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: colors.alertAmber,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                    // Scheduled active medicines grouped by name.
                    if (scheduledGroups.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _SectionLabel(
                        title: 'scheduled',
                        count: scheduledGroups.length,
                      ),
                      const SizedBox(height: 8),
                      ...scheduledGroups.map(
                        (group) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _MedicineGroupCard(
                            group: group,
                            isAsNeededSection: false,
                            onOpenDetail: (med) => _openDetail(vm, med),
                          ),
                        ),
                      ),
                    ],
                    // Unscheduled / as-needed medicines.
                    if (asNeededGroups.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      _SectionLabel(
                        title: 'as needed',
                        count: asNeededGroups.length,
                      ),
                      const SizedBox(height: 8),
                      ...asNeededGroups.map(
                        (group) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _MedicineGroupCard(
                            group: group,
                            isAsNeededSection: true,
                            onOpenDetail: (med) => _openDetail(vm, med),
                          ),
                        ),
                      ),
                    ],
                    // Paused medicines kept quiet at the bottom.
                    if (pausedGroups.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      _SectionLabel(
                        title: 'paused',
                        count: pausedGroups.length,
                      ),
                      const SizedBox(height: 8),
                      ...pausedGroups.map(
                        (group) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _MedicineGroupCard(
                            group: group,
                            isAsNeededSection: group.primary.isAsNeeded,
                            onOpenDetail: (med) => _openDetail(vm, med),
                          ),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MedicineGroup {
  final List<Medicine> items;
  const _MedicineGroup({required this.items});

  Medicine get primary => items.first;
  bool get hasMultipleSchedules => items.length > 1;
}

class _SectionLabel extends StatelessWidget {
  final String title;
  final int count;
  final Color? accent;

  const _SectionLabel({
    required this.title,
    required this.count,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: [
          Text(
            title,
            style: AppTypography.sans(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: accent ?? colors.textSecondary,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: AppTypography.mono(
              fontSize: 11,
              color: accent ?? colors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DotCount extends StatelessWidget {
  final Color color;
  final String text;

  const _DotCount({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.mono(
              fontSize: 11,
              color: colors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class _MedicineGroupCard extends StatelessWidget {
  final _MedicineGroup group;
  final bool isAsNeededSection;
  final ValueChanged<Medicine> onOpenDetail;

  const _MedicineGroupCard({
    required this.group,
    required this.isAsNeededSection,
    required this.onOpenDetail,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final med = group.primary;
    final muted = !med.isActive;
    final metaParts = <String>[
      if (med.hasExplicitDose) med.displayDose,
      if (!isAsNeededSection)
        med.frequency.toLowerCase() == Medicine.freqDaily
            ? 'every day'
            : med.frequency.toLowerCase(),
      if (group.hasMultipleSchedules) '${group.items.length} times',
    ];

    if (!group.hasMultipleSchedules) {
      return FocusableSurface(
        semanticLabel: 'open ${med.name} details',
        shrinkWrap: false,
        borderRadius: BorderRadius.circular(14),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(14),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        onTap: () => onOpenDetail(med),
        child: Row(
          children: [
            Hero(
              tag: 'med-format-${med.id}',
              child: MedicineFormatIcon(
                format: med.format,
                isUrgent: med.isCritical && med.isActive,
                isMuted: muted,
                size: 36,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    med.name.toLowerCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      color: muted ? colors.textSecondary : colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    [
                      if (metaParts.isNotEmpty) metaParts.join(' · '),
                      if (!isAsNeededSection) med.scheduledTime,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.mono(
                      fontSize: 11,
                      color: colors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _StockPill(medicine: med),
            const SizedBox(width: 2),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: colors.textTertiary,
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Hero(
                tag: 'med-format-${med.id}',
                child: MedicineFormatIcon(
                  format: med.format,
                  isUrgent: group.items.any((m) => m.isCritical && m.isActive),
                  isMuted: muted,
                  size: 36,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      med.name.toLowerCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: muted
                            ? colors.textSecondary
                            : colors.textPrimary,
                      ),
                    ),
                    if (metaParts.isNotEmpty) ...[
                      const SizedBox(height: 1),
                      Text(
                        metaParts.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.mono(
                          fontSize: 11,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (int i = 0; i < group.items.length; i++) ...[
            Divider(
              height: 1,
              color: colors.textPrimary.withValues(alpha: 0.06),
            ),
            FocusableSurface(
              semanticLabel:
                  'open ${group.items[i].name} at ${group.items[i].scheduledTime}',
              shrinkWrap: false,
              borderRadius: BorderRadius.circular(8),
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
              onTap: () => onOpenDetail(group.items[i]),
              child: Row(
                children: [
                  Text(
                    group.items[i].scheduledTime,
                    style: AppTypography.mono(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: muted ? colors.textSecondary : colors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      group.items[i].shortFoodTiming,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.sans(
                        fontSize: 12,
                        color: colors.textTertiary,
                      ),
                    ),
                  ),
                  _StockPill(medicine: group.items[i]),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 17,
                    color: colors.textTertiary,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StockPill extends StatelessWidget {
  final Medicine medicine;

  const _StockPill({required this.medicine});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isLow = medicine.isLowStock && medicine.isActive;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: isLow ? colors.alertAmberMuted : colors.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '${medicine.currentStock} left',
        style: AppTypography.mono(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: isLow ? colors.alertAmber : colors.textTertiary,
        ),
      ),
    );
  }
}
