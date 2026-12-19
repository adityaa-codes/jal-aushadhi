import 'package:material_ui/material_ui.dart';
import '../../../../domain/models/medicine.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/compact_switch.dart';
import '../../../core/widgets/medicine_dose_card.dart';
import '../../../core/widgets/monochrome_fill_bar.dart';
import '../view_models/medicine_view_model.dart';
import 'add_medicine_modal.dart';
import 'widgets/medicine_locker_cards.dart';
import 'widgets/medicine_locker_dialogs.dart';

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
    if (!widget.viewModel.hasLoaded && !widget.viewModel.isLoading) {
      widget.viewModel.loadMedicines();
    }
  }

  Future<void> _openAddModal(MedicineViewModel vm) {
    return MedicineFormModal.show(
      context,
      onSave: (med) async {
        await vm.addMedicine(med);
        if (!mounted) return;
        AppFeedback.show(
          context,
          message: '✓ ${med.name} added to locker',
          accentColor: AppColors.of(context).sage,
        );
      },
    );
  }

  Future<void> _openEditModal(Medicine med, MedicineViewModel vm) {
    return MedicineFormModal.show(
      context,
      initialMedicine: med,
      onSave: (updated) async {
        await vm.updateMedicine(updated);
        if (!mounted) return;
        AppFeedback.show(
          context,
          message: '✓ ${updated.name} updated',
          accentColor: AppColors.of(context).sage,
        );
      },
    );
  }

  Future<void> _handleRefill(Medicine med, MedicineViewModel vm) async {
    final amount = await showMedicineRefillDialog(context, medicine: med);
    if (amount == null || !mounted) return;
    await vm.refill(med, amount);
    if (!mounted) return;
    AppFeedback.show(
      context,
      message: '✓ added +$amount to ${med.name}',
      accentColor: AppColors.of(context).sage,
    );
  }

  Future<void> _handleDelete(Medicine med, MedicineViewModel vm) async {
    final confirmed = await showDeleteMedicineDialog(context, medicine: med);
    if (confirmed != true || !mounted) return;
    await vm.deleteMedicine(med.id);
    if (!mounted) return;
    AppFeedback.show(
      context,
      message: '${med.name} removed from locker',
      accentColor: AppColors.of(context).textTertiary,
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

        return Scaffold(
          body: SafeArea(
            child: RefreshIndicator(
              color: colors.sage,
              backgroundColor: colors.surface,
              onRefresh: vm.loadMedicines,
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                children: [
                  _buildHeader(colors, activeCount, lowStock.length, vm),
                  const SizedBox(height: 14),
                  if (vm.errorMessage != null) ...[
                    Container(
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
                    const SizedBox(height: 14),
                  ],
                  if (lowStock.isNotEmpty) ...[
                    MedicineRefillBanners(
                      lowStockMedicines: lowStock,
                      onQuickRefill: (med) => vm.refill(med, 30),
                    ),
                    const SizedBox(height: 14),
                  ],
                  MedicineComplianceCard(adherence: vm.adherence),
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

  Widget _buildHeader(
    AppColorTokens colors,
    int activeCount,
    int refillCount,
    MedicineViewModel vm,
  ) {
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
                  style: AppTypography.headlineMedium.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '$activeCount active · $refillCount refill',
                style: AppTypography.labelMono.copyWith(
                  color: colors.textSecondary,
                ),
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
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          onPressed: () => _openAddModal(vm),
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

  Widget _buildMedicinesList(AppColorTokens colors, MedicineViewModel vm) {
    if (vm.medicines.isEmpty) {
      return MedicineEmptyLockerCard(onAddMedicine: () => _openAddModal(vm));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            'lockers',
            style: AppTypography.headlineSmall.copyWith(
              color: colors.textPrimary,
            ),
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
      footer: _buildStockFooter(colors, med, vm),
    );
  }

  Widget _buildStockFooter(
    AppColorTokens colors,
    Medicine med,
    MedicineViewModel vm,
  ) {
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
                style: AppTypography.mono(
                  fontSize: 12,
                  color: colors.textTertiary,
                ),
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
          semanticLabel:
              '${med.name} stock level: ${med.currentStock} of ${med.totalQuantity}',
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
          onPressed: () => _handleRefill(med, vm),
        ),
        IconButton(
          icon: Icon(Icons.edit_outlined, size: 18, color: colors.slateBlue),
          tooltip: 'Edit ${med.name}',
          padding: const EdgeInsets.all(8),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: () => _openEditModal(med, vm),
        ),
        IconButton(
          icon: Icon(
            Icons.delete_outline,
            size: 18,
            color: colors.textTertiary,
          ),
          tooltip: 'Delete ${med.name}',
          padding: const EdgeInsets.all(8),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: () => _handleDelete(med, vm),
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
  }
}
