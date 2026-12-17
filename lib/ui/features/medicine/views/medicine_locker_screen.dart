import 'package:flutter/material.dart';
import '../../../../domain/models/medicine.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/compact_switch.dart';
import '../../../core/widgets/medicine_dose_card.dart';
import '../../../core/widgets/monochrome_fill_bar.dart';
import '../../../core/widgets/stepper_control.dart';
import '../view_models/medicine_view_model.dart';
import 'add_medicine_modal.dart';

class MedicineLockerScreen extends StatefulWidget {
  final MedicineViewModel viewModel;

  const MedicineLockerScreen({super.key, required this.viewModel});

  @override
  State<MedicineLockerScreen> createState() => _MedicineLockerScreenState();
}

class _MedicineLockerScreenState extends State<MedicineLockerScreen> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.loadMedicines();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.viewModel, ThemeController.instance]),
      builder: (context, _) {
        final vm = widget.viewModel;
        final colors = AppColors.of(context);
        final lowStock = vm.lowStockMedicines;
        final activeCount = vm.medicines.where((m) => m.isActive).length;

        return Scaffold(
          body: SafeArea(
            child: RefreshIndicator(
              color: colors.sage,
              backgroundColor: colors.surface,
              onRefresh: vm.loadMedicines,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                children: [
                  _buildHeader(colors, activeCount, lowStock.length),
                  const SizedBox(height: 14),
                  if (lowStock.isNotEmpty) ...[
                    _buildRefillBanners(colors, lowStock, vm),
                    const SizedBox(height: 14),
                  ],
                  _buildAdherenceCard(colors, vm),
                  const SizedBox(height: 16),
                  _buildMedicinesList(colors, vm),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(AppColorTokens colors, int activeCount, int refillCount) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'meds',
                  style: AppTypography.headlineMedium.copyWith(color: colors.textPrimary),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$activeCount active · $refillCount refill',
                style: AppTypography.labelMono.copyWith(color: colors.textSecondary),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.sage,
            foregroundColor: colors.onPrimary,
            elevation: 0,
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          ),
          onPressed: () {
            MedicineFormModal.show(
              context,
              onSave: (med) => widget.viewModel.addMedicine(med),
            );
          },
          child: Text(
            '+ add',
            style: AppTypography.mono(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: colors.onPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRefillBanners(
    AppColorTokens colors,
    List<Medicine> lowStock,
    MedicineViewModel vm,
  ) {
    return Column(
      children: lowStock.map((med) {
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: colors.alertAmberMuted,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.alertAmber.withValues(alpha: 0.5)),
          ),
          child: Row(
            children: [
              Icon(Icons.warning_amber_rounded, size: 18, color: colors.alertAmber),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${med.name} ${med.dosage}${med.unit} · ${med.currentStock} left (${med.estimatedSupplyLabel})',
                  style: AppTypography.mono(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: colors.alertAmber,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                button: true,
                label: 'Quick refill ${med.name} by 30',
                excludeSemantics: true,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => vm.refill(med, 30),
                    borderRadius: BorderRadius.circular(5),
                    focusColor: colors.borderFocused.withValues(alpha: 0.25),
                    child: Ink(
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated,
                        border: Border.all(color: colors.alertAmber),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        child: Text(
                          '+30',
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
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildAdherenceCard(AppColorTokens colors, MedicineViewModel vm) {
    final int? score = vm.adherence['score'] as int?;
    final scoreText = score != null ? '$score%' : '--';
    final taken = vm.adherence['taken'] ?? 0;
    final snoozed = vm.adherence['snoozed'] ?? 0;
    final skipped = vm.adherence['skipped'] ?? 0;
    final isEmpty = score == null && taken == 0 && snoozed == 0 && skipped == 0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'compliance',
                style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
              ),
              Text(
                scoreText,
                style: AppTypography.mono(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: colors.sageLight,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isEmpty
                ? 'no adherence records in window'
                : '$taken taken · $snoozed snoozed · $skipped skipped',
            style: AppTypography.mono(fontSize: 12, color: colors.textSecondary),
          ),
          const SizedBox(height: 8),
          MonochromeFillBar(
            progress: score != null ? (score / 100).toDouble() : 0.0,
            fillColor: colors.sage,
            height: 6,
            semanticLabel: score != null
                ? 'Medication compliance score: $score percent'
                : 'Medication compliance score: no records',
          ),
        ],
      ),
    );
  }

  Widget _buildMedicinesList(AppColorTokens colors, MedicineViewModel vm) {
    if (vm.medicines.isEmpty) {
      return _buildEmptyMedicinesCard(colors, vm);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            'lockers',
            style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
          ),
        ),
        const SizedBox(height: 8),
        ...vm.medicines.map((med) => _buildMedicineRow(colors, med, vm)),
      ],
    );
  }

  Widget _buildMedicineRow(
    AppColorTokens colors,
    Medicine med,
    MedicineViewModel vm,
  ) {
    return MedicineDoseCard(
      medicine: med,
      status: vm.getTodayDoseStatus(med.id),
      padding: const EdgeInsets.all(14),
      marginBottom: 10,
      showStatusChip: false,
      emphasizeCriticalBorder: false,
      extraTitleBadge: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: colors.surfaceElevated,
          border: Border.all(color: colors.border),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          med.frequency,
          style: AppTypography.mono(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: colors.textSecondary,
          ),
        ),
      ),
      headerTrailing: CompactSwitch(
        semanticLabel: 'Toggle ${med.name} active reminder',
        value: med.isActive,
        activeThumbColor: colors.sage,
        activeTrackColor: colors.sageMuted,
        onChanged: (_) => vm.toggleActive(med),
      ),
      onToggleDose: (action) async {
        await vm.toggleDose(med, action);
        if (!mounted) return;
        showDoseActionFeedback(context, med, vm.getTodayDoseStatus(med.id));
      },
      footer: Builder(
        builder: (_) {
          final isLargeText = MediaQuery.textScalerOf(context).scale(1.0) > 1.35;
          final stockColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 2,
                  children: [
                    Text(
                      'stock: ${med.currentStock}/${med.totalQuantity} (${med.estimatedSupplyLabel})',
                      style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
                    ),
                    if (med.isLowStock)
                      Text(
                        'low stock',
                        style: AppTypography.mono(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: colors.alertAmber,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 5),
              MonochromeFillBar(
                progress: med.stockProgress,
                fillColor: med.isLowStock ? colors.alertAmber : colors.sage,
                height: 5,
                semanticLabel: '${med.name} stock level: ${med.currentStock} of ${med.totalQuantity}',
              ),
            ],
          );

          final actionsRow = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: Icon(Icons.add_box_outlined, size: 18, color: colors.sage),
                tooltip: 'Refill ${med.name}',
                padding: const EdgeInsets.all(8),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => _showRefillDialog(med, vm),
              ),
              IconButton(
                icon: Icon(Icons.edit_outlined, size: 18, color: colors.slateBlue),
                tooltip: 'Edit ${med.name}',
                padding: const EdgeInsets.all(8),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () {
                  MedicineFormModal.show(
                    context,
                    initialMedicine: med,
                    onSave: (updated) async {
                      await vm.updateMedicine(updated);
                      if (mounted) {
                        AppFeedback.show(
                          context,
                          message: '✓ ${updated.name} updated',
                          accentColor: colors.sage,
                        );
                      }
                    },
                  );
                },
              ),
              IconButton(
                icon: Icon(Icons.delete_outline, size: 18, color: colors.textTertiary),
                tooltip: 'Delete ${med.name}',
                padding: const EdgeInsets.all(8),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => _confirmDelete(med, vm),
              ),
            ],
          );

          if (isLargeText) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                stockColumn,
                const SizedBox(height: 6),
                Align(alignment: Alignment.centerRight, child: actionsRow),
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: stockColumn),
              const SizedBox(width: 4),
              actionsRow,
            ],
          );
        },
      ),
    );
  }

  void _showRefillDialog(Medicine med, MedicineViewModel vm) {
    int refillAmount = 30;
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final colors = AppColors.of(ctx);
            return AlertDialog(
              backgroundColor: colors.surface,
              shape: RoundedRectangleBorder(
                side: BorderSide(color: colors.border, width: 1.2),
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: colors.sageMuted.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: colors.sage.withValues(alpha: 0.4)),
                    ),
                    child: Icon(Icons.inventory_2_outlined, size: 20, color: colors.sage),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'refill ${med.name}',
                      style: AppTypography.headlineSmall.copyWith(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'current stock: ${med.currentStock}/${med.totalQuantity}',
                    style: AppTypography.mono(fontSize: 12.5, color: colors.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: StepperControl(
                      itemLabel: 'refill amount',
                      valueText: '+$refillAmount',
                      accentColor: colors.sage,
                      onDecrement: () {
                        if (refillAmount > 1) {
                          setDialogState(() => refillAmount = (refillAmount - 5).clamp(1, 500));
                        }
                      },
                      onIncrement: () {
                        setDialogState(() => refillAmount = (refillAmount + 5).clamp(1, 500));
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.spaceEvenly,
                    spacing: 6,
                    runSpacing: 6,
                    children: [10, 15, 30, 60].map((preset) {
                      final selected = refillAmount == preset;
                      return Semantics(
                        button: true,
                        selected: selected,
                        label: 'Refill $preset units',
                        excludeSemantics: true,
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => setDialogState(() => refillAmount = preset),
                            borderRadius: BorderRadius.circular(6),
                            focusColor: colors.borderFocused.withValues(alpha: 0.25),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                              child: Center(
                                widthFactor: 1,
                                child: Ink(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? colors.sageMuted.withValues(alpha: 0.4)
                                        : colors.surfaceElevated,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: selected ? colors.sage : colors.border,
                                    ),
                                  ),
                                  child: Text(
                                    '+$preset',
                                    style: AppTypography.mono(
                                      fontSize: 12,
                                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                      color: selected ? colors.sageLight : colors.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(
                    'cancel',
                    style: AppTypography.mono(fontSize: 13, color: colors.textSecondary),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.sage,
                    foregroundColor: colors.onPrimary,
                    minimumSize: const Size(48, 48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  ),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await vm.refill(med, refillAmount);
                    if (mounted) {
                      AppFeedback.show(
                        context,
                        message: '✓ added +$refillAmount to ${med.name}',
                        accentColor: colors.sage,
                      );
                    }
                  },
                  child: Text(
                    'confirm refill',
                    style: AppTypography.mono(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: colors.onPrimary,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _confirmDelete(Medicine med, MedicineViewModel vm) {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final colors = AppColors.of(ctx);
        return AlertDialog(
          backgroundColor: colors.surface,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: colors.border, width: 1.2),
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colors.alertRedMuted,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colors.alertRed.withValues(alpha: 0.3)),
                ),
                child: Icon(Icons.delete_outline, size: 20, color: colors.alertRed),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'delete medicine',
                  style: AppTypography.headlineSmall.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'remove ${med.name} from locker? this cannot be undone.',
            style: AppTypography.bodySmall.copyWith(
              fontSize: 13.5,
              height: 1.45,
              color: colors.textPrimary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'cancel',
                style: AppTypography.mono(fontSize: 13, color: colors.textSecondary),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.alertRed,
                foregroundColor: colors.onPrimary,
                minimumSize: const Size(48, 48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              ),
              onPressed: () {
                vm.deleteMedicine(med.id);
                Navigator.pop(ctx);
              },
              child: Text(
                'delete',
                style: AppTypography.mono(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: colors.onPrimary,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildEmptyMedicinesCard(AppColorTokens colors, MedicineViewModel vm) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.sageMuted.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.sage.withValues(alpha: 0.4)),
                ),
                child: Icon(Icons.medication_outlined, size: 20, color: colors.sage),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'medicine vault is empty',
                      style: AppTypography.headlineSmall.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'clinical regimen features ready to configure:',
                      style: AppTypography.mono(fontSize: 11.5, color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _EducationalFeatureTile(
            icon: Icons.restaurant_outlined,
            title: 'food-synchronized reminders',
            description:
                'precision dose timing relative to meals (fasting, before, with, or after food) with gastric enzyme buffer pauses.',
          ),
          const SizedBox(height: 10),
          _EducationalFeatureTile(
            icon: Icons.alarm_on_outlined,
            title: 'critical wake alarms',
            description:
                'system wake-locks that ring even during OS Doze mode to ensure life-critical doses are never missed.',
          ),
          const SizedBox(height: 10),
          _EducationalFeatureTile(
            icon: Icons.inventory_2_outlined,
            title: 'auto inventory tracking',
            description:
                'automatic stock countdown per dose logged with early refill alerts before running out.',
          ),
          const SizedBox(height: 18),
          Center(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.sage,
                foregroundColor: colors.onPrimary,
                elevation: 0,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              onPressed: () {
                MedicineFormModal.show(
                  context,
                  onSave: (med) => vm.addMedicine(med),
                );
              },
              child: Text(
                '+ add medicine',
                style: AppTypography.mono(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colors.onPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EducationalFeatureTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _EducationalFeatureTile({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 2),
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: colors.border),
            ),
            child: Icon(icon, size: 15, color: colors.sage),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.mono(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: AppTypography.mono(fontSize: 11.5, color: colors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
