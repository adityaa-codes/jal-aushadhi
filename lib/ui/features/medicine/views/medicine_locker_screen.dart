import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/monochrome_fill_bar.dart';
import '../../../core/widgets/dose_toggle_group.dart';
import '../../../core/widgets/compact_switch.dart';
import '../../../core/widgets/app_feedback.dart';
import '../view_models/medicine_view_model.dart';
import 'add_medicine_modal.dart';
import '../../../../domain/models/medicine.dart';

import '../../../core/theme/theme_controller.dart';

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
        final lowStock = vm.lowStockMedicines;
        final activeCount = vm.medicines.where((m) => m.isActive).length;

        return Scaffold(
          body: SafeArea(
            child: RefreshIndicator(
              color: AppColors.sage,
              backgroundColor: AppColors.surface,
              onRefresh: vm.loadMedicines,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                children: [
                  // 1. Header with Add CTA
                  _buildHeader(activeCount, lowStock.length),
                  const SizedBox(height: 14),

                  // 2. Refill Alert Banner (if any)
                  if (lowStock.isNotEmpty) ...[
                    _buildRefillBanner(lowStock.first, vm),
                    const SizedBox(height: 14),
                  ],

                  // 3. Adherence Score Card
                  _buildAdherenceCard(vm),
                  const SizedBox(height: 16),

                  // 4. Medicines List
                  _buildMedicinesList(vm),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(int activeCount, int refillCount) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('meds', style: AppTypography.headlineMedium),
            const SizedBox(height: 2),
            Text(
              '$activeCount active · $refillCount refill',
              style: AppTypography.labelMono.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.sage,
            foregroundColor: AppColors.onPrimary,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          ),
          onPressed: () {
            AddMedicineModal.show(context, onSave: (med) => widget.viewModel.addMedicine(med));
          },
          child: Text(
            '+ add',
            style: AppTypography.mono(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.onPrimary),
          ),
        ),
      ],
    );
  }

  Widget _buildRefillBanner(Medicine med, MedicineViewModel vm) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.alertAmberMuted,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.alertAmber.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, size: 18, color: AppColors.alertAmber),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${med.name} ${med.dosage}${med.unit} · ${med.currentStock} left (${med.estimatedDaysLeft}d left)',
              style: AppTypography.mono(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.alertAmber),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: () => vm.refill(med, 30),
            borderRadius: BorderRadius.circular(5),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                border: Border.all(color: AppColors.alertAmber),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                '+30',
                style: AppTypography.mono(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.alertAmber),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdherenceCard(MedicineViewModel vm) {
    final score = vm.adherence['score'] ?? 94;
    final taken = vm.adherence['taken'] ?? 24;
    final snoozed = vm.adherence['snoozed'] ?? 1;
    final skipped = vm.adherence['skipped'] ?? 0;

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
              Text('compliance', style: AppTypography.labelMono),
              Text('$score%', style: AppTypography.mono(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.sageLight)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '$taken taken · $snoozed snoozed · $skipped skipped',
            style: AppTypography.mono(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          MonochromeFillBar(
            progress: (score / 100).toDouble(),
            fillColor: AppColors.sage,
            height: 6,
          ),
        ],
      ),
    );
  }

  Widget _buildMedicinesList(MedicineViewModel vm) {
    if (vm.medicines.isEmpty) {
      return _buildEmptyMedicinesCard(vm);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('lockers', style: AppTypography.headlineSmall),
        const SizedBox(height: 8),
        ...vm.medicines.map((med) => _buildMedicineRow(med, vm)),
      ],
    );
  }

  Widget _buildMedicineRow(Medicine med, MedicineViewModel vm) {
    final status = vm.getTodayDoseStatus(med.id);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: status?.action == 'taken'
              ? AppColors.sage
              : (med.isLowStock ? AppColors.alertAmber.withValues(alpha: 0.5) : AppColors.border),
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
                        style: AppTypography.mono(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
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
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        border: Border.all(color: AppColors.border),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        med.frequency,
                        style: AppTypography.mono(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
              CompactSwitch(
                value: med.isActive,
                activeThumbColor: AppColors.sage,
                activeTrackColor: AppColors.sageMuted,
                onChanged: (_) => vm.toggleActive(med),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '${med.scheduledTime} · ${med.foodTiming}',
            style: AppTypography.mono(fontSize: 12.5, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 10),

          // Dose Toggle Group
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
          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'stock: ${med.currentStock}/${med.totalQuantity} (${med.estimatedDaysLeft}d left)',
                            style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (med.isLowStock) ...[
                          const SizedBox(width: 4),
                          Text(
                            'low stock',
                            style: AppTypography.mono(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.alertAmber),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    MonochromeFillBar(
                      progress: med.stockProgress,
                      fillColor: med.isLowStock ? AppColors.alertAmber : AppColors.sage,
                      height: 5,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Semantics(
                button: true,
                label: 'Delete medicine',
                child: IconButton(
                  icon: Icon(Icons.delete_outline, size: 18, color: AppColors.textTertiary),
                  tooltip: 'Delete medicine',
                  padding: const EdgeInsets.all(8),
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  onPressed: () => _confirmDelete(med, vm),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _confirmDelete(Medicine med, MedicineViewModel vm) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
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
                color: AppColors.alertRedMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.alertRed.withValues(alpha: 0.3)),
              ),
              child: Icon(Icons.delete_outline, size: 20, color: AppColors.alertRed),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text('delete medicine', style: AppTypography.headlineSmall.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        content: Text(
          'remove ${med.name} from locker? this cannot be undone.',
          style: AppTypography.bodySmall.copyWith(fontSize: 13.5, height: 1.45, color: AppColors.textPrimary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('cancel', style: AppTypography.mono(fontSize: 13, color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.alertRed,
              foregroundColor: AppColors.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            ),
            onPressed: () {
              vm.deleteMedicine(med.id);
              Navigator.pop(ctx);
            },
            child: Text('delete', style: AppTypography.mono(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.onPrimary)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyMedicinesCard(MedicineViewModel vm) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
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
                  color: AppColors.sageMuted.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.sage.withValues(alpha: 0.4)),
                ),
                child: Icon(Icons.medication_outlined, size: 20, color: AppColors.sage),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('medicine vault is empty', style: AppTypography.headlineSmall.copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text('clinical regimen features ready to configure:', style: AppTypography.mono(fontSize: 11.5, color: AppColors.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildEducationalFeatureTile(
            icon: Icons.restaurant_outlined,
            title: 'food-synchronized reminders',
            description: 'precision dose timing relative to meals (fasting, before, with, or after food) with gastric enzyme buffer pauses.',
          ),
          const SizedBox(height: 10),
          _buildEducationalFeatureTile(
            icon: Icons.alarm_on_outlined,
            title: 'critical wake alarms',
            description: 'system wake-locks that ring even during OS Doze mode to ensure life-critical doses are never missed.',
          ),
          const SizedBox(height: 10),
          _buildEducationalFeatureTile(
            icon: Icons.inventory_2_outlined,
            title: 'auto inventory tracking',
            description: 'automatic stock countdown per dose logged with early refill alerts before running out.',
          ),
          const SizedBox(height: 18),
          Center(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.sage,
                foregroundColor: AppColors.onPrimary,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              onPressed: () {
                AddMedicineModal.show(context, onSave: (med) => vm.addMedicine(med));
              },
              child: Text(
                '+ add medicine',
                style: AppTypography.mono(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.onPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEducationalFeatureTile({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 2),
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: AppColors.border),
            ),
            child: Icon(icon, size: 15, color: AppColors.sage),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.mono(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: AppTypography.mono(fontSize: 11.5, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
