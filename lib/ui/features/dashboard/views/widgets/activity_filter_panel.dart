import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';
import '../../view_models/activity_log_view_model.dart';

/// Search bar, range summary counters, and range/type/status filter chips for ActivityLogScreen.
class ActivityFilterPanel extends StatelessWidget {
  final ActivityLogViewModel viewModel;
  final TextEditingController searchController;
  final VoidCallback onClearSearch;

  const ActivityFilterPanel({
    super.key,
    required this.viewModel,
    required this.searchController,
    required this.onClearSearch,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final compliance = viewModel.complianceRate;
    final waterDisplay = '${NumberFormat('#,###').format(viewModel.totalWaterMl)}ml';

    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: colors.border),
          ),
          child: TextField(
            controller: searchController,
            onChanged: viewModel.setSearchQuery,
            style: AppTypography.mono(fontSize: 13, color: colors.textPrimary),
            decoration: InputDecoration(
              hintText: 'search medicine, note, or amount...',
              hintStyle: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
              prefixIcon: Icon(Icons.search, size: 17, color: colors.textTertiary),
              suffixIcon: viewModel.searchQuery.isNotEmpty
                  ? IconButton(
                      icon: Icon(Icons.close, size: 16, color: colors.textTertiary),
                      tooltip: 'Clear search filter',
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      onPressed: onClearSearch,
                    )
                  : null,
              border: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: _StatCell(
                  label: 'water (${viewModel.selectedRange})',
                  value: waterDisplay,
                  icon: Icons.water_drop_outlined,
                  accentColor: colors.slateBlue,
                ),
              ),
              Container(width: 1, height: 32, color: colors.border.withValues(alpha: 0.6)),
              Expanded(
                child: _StatCell(
                  label: 'doses taken',
                  value: '${viewModel.takenDoses}',
                  icon: Icons.check,
                  accentColor: colors.sage,
                ),
              ),
              Container(width: 1, height: 32, color: colors.border.withValues(alpha: 0.6)),
              Expanded(
                child: _StatCell(
                  label: 'compliance',
                  value: compliance != null ? '$compliance%' : '--',
                  icon: Icons.insights,
                  accentColor: compliance == null
                      ? colors.textTertiary
                      : (compliance >= 80 ? colors.sage : colors.alertAmber),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _FilterRow(
                label: 'range',
                chips: Row(
                  children: ['today', 'yesterday', 'this week', 'all time'].map((range) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: _FilterChipItem(
                        label: range,
                        isSelected: viewModel.selectedRange == range,
                        selectedColor: colors.slateBlue,
                        onTap: () => viewModel.setRange(range),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 8),
              _FilterRow(
                label: 'type',
                chips: Row(
                  children: [
                    _FilterChipItem(
                      label: 'all',
                      isSelected: viewModel.selectedType == 'all',
                      selectedColor: colors.sage,
                      onTap: () => viewModel.setType('all'),
                    ),
                    const SizedBox(width: 6),
                    _FilterChipItem(
                      label: 'water only',
                      isSelected: viewModel.selectedType == 'water only',
                      selectedColor: colors.slateBlue,
                      icon: Icons.water_drop_outlined,
                      onTap: () => viewModel.setType('water only'),
                    ),
                    const SizedBox(width: 6),
                    _FilterChipItem(
                      label: 'medicine only',
                      isSelected: viewModel.selectedType == 'medicine only',
                      selectedColor: colors.sage,
                      icon: Icons.medication_outlined,
                      onTap: () => viewModel.setType('medicine only'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              _FilterRow(
                label: 'status',
                chips: Row(
                  children: [
                    _FilterChipItem(
                      label: 'all status',
                      isSelected: viewModel.selectedStatus == 'all status',
                      selectedColor: colors.sage,
                      onTap: () => viewModel.setStatus('all status'),
                    ),
                    const SizedBox(width: 6),
                    _FilterChipItem(
                      label: 'taken',
                      isSelected: viewModel.selectedStatus == 'taken',
                      selectedColor: colors.sage,
                      icon: Icons.check,
                      onTap: () => viewModel.setStatus('taken'),
                    ),
                    const SizedBox(width: 6),
                    _FilterChipItem(
                      label: 'skipped',
                      isSelected: viewModel.selectedStatus == 'skipped',
                      selectedColor: colors.alertRed,
                      icon: Icons.close,
                      onTap: () => viewModel.setStatus('skipped'),
                    ),
                    const SizedBox(width: 6),
                    _FilterChipItem(
                      label: 'snoozed',
                      isSelected: viewModel.selectedStatus == 'snoozed',
                      selectedColor: colors.alertAmber,
                      icon: Icons.snooze,
                      onTap: () => viewModel.setStatus('snoozed'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FilterRow extends StatelessWidget {
  final String label;
  final Widget chips;

  const _FilterRow({required this.label, required this.chips});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isLargeText = MediaQuery.textScalerOf(context).scale(1.0) > 1.35;
    final labelText = Text(
      label,
      style: AppTypography.mono(fontSize: 11, color: colors.textTertiary),
    );
    final scroller = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: chips,
    );
    if (isLargeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [labelText, const SizedBox(height: 4), scroller],
      );
    }
    return Row(
      children: [
        SizedBox(width: 50, child: labelText),
        Expanded(child: scroller),
      ],
    );
  }
}

class _StatCell extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color accentColor;

  const _StatCell({
    required this.label,
    required this.value,
    required this.icon,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      label: '${label.toLowerCase()}: $value',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 12, color: accentColor),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label.toLowerCase(),
            style: AppTypography.mono(fontSize: 10.5, color: colors.textTertiary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final Color? selectedColor;
  final IconData? icon;

  const _FilterChipItem({
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.selectedColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Filter: $label',
      excludeFromSemantics: true,
      child: CompactChip(
        label: label,
        isSelected: isSelected,
        onTap: onTap,
        selectedColor: selectedColor,
        icon: icon,
      ),
    );
  }
}
