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
import '../../../core/widgets/monochrome_fill_bar.dart';
import '../../../core/widgets/progress_ring.dart';
import '../../settings/view_models/settings_view_model.dart';
import '../view_models/medicine_view_model.dart';
import 'add_medicine_modal.dart';
import 'doctor_summary_screen.dart';
import 'medicine_detail_screen.dart';

/// Calm v2 `meds` tab: header with `pdf` icon beside `+ add`, adherence radial ring + 7d strip,
/// dynamic bottle/strip refill cards, and rows pushing `MedicineDetailScreen`.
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final colors = AppColors.of(context);
        final lowStock = vm.activeLowStockMedicines;
        final activeCount = vm.medicines.where((m) => m.isActive).length;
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
                                'meds',
                                style: AppTypography.headlineMedium.copyWith(
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            Text(
                              '$activeCount active · ${lowStock.length} low',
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
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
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
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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
                  const SizedBox(height: 12),
                  // Compact adherence radial card.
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
                          size: 54,
                          strokeWidth: 5,
                          color: colors.sage,
                          child: Text(
                            score != null ? '$score%' : '--',
                            key: ValueKey<String>(score != null ? '$score%' : '--'),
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
                              Text(
                                'last 7 days · $dueTotal due',
                                style: AppTypography.headlineSmall.copyWith(
                                  fontSize: 14,
                                  color: colors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 10,
                                runSpacing: 4,
                                children: [
                                  _DotCount(color: colors.sage, text: '$taken taken'),
                                  _DotCount(color: colors.alertAmber, text: '$snoozed snoozed'),
                                  _DotCount(color: colors.alertRed, text: '$skipped skipped'),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedSize(
                    duration: AppMotion.durationOf(context, AppMotion.medium),
                    curve: AppMotion.curve,
                    alignment: Alignment.topCenter,
                    child: lowStock.isEmpty
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Column(
                              children: lowStock
                                  .map(
                                    (med) => Container(
                                      key: ValueKey<String>('low-${med.id}'),
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 9,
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
                                            borderRadius:
                                                BorderRadius.circular(999),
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
                                              final add = med.effectiveRefillSize;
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
                                  )
                                  .toList(),
                            ),
                          ),
                  ),
                  const SizedBox(height: 12),
                  if (vm.medicines.isEmpty)
                    Container(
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
                  else
                    ...vm.medicines.map(
                      (med) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _MedicineListRow(
                          medicine: med,
                          onTap: () {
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
                          },
                        ),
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

class _MedicineListRow extends StatelessWidget {
  final Medicine medicine;
  final VoidCallback onTap;

  const _MedicineListRow({required this.medicine, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final muted = !medicine.isActive;
    return FocusableSurface(
      semanticLabel: 'open ${medicine.name} details',
      shrinkWrap: false,
      borderRadius: BorderRadius.circular(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          MedicineFormatIcon(
            format: medicine.format,
            isUrgent: medicine.isCritical && medicine.isActive,
            isMuted: muted,
            size: 36,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        medicine.name.toLowerCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                          color: muted ? colors.textSecondary : colors.textPrimary,
                        ),
                      ),
                    ),
                    if (!medicine.isActive) ...[
                      const SizedBox(width: 6),
                      Text(
                        'paused',
                        style: AppTypography.mono(
                          fontSize: 10,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  '${medicine.dosage} ${medicine.unit} · ${medicine.scheduledTime} · ${medicine.frequency.toLowerCase()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono(
                    fontSize: 11,
                    color: colors.textTertiary,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: MonochromeFillBar(
                        progress: medicine.stockProgress,
                        fillColor: medicine.isLowStock ? colors.alertAmber : colors.sage,
                        height: 4,
                        semanticLabel: '${medicine.name} stock bar',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${medicine.currentStock}',
                      style: AppTypography.mono(
                        fontSize: 10.5,
                        color: medicine.isLowStock
                            ? colors.alertAmber
                            : colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: colors.textTertiary,
          ),
        ],
      ),
    );
  }
}
