import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../view_models/activity_log_view_model.dart';
import 'activity_stat_cell.dart';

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
        TextField(
          controller: searchController,
          onChanged: viewModel.setSearchQuery,
          style: AppTypography.bodyMedium.copyWith(color: colors.textPrimary),
          decoration: InputDecoration(
            hintText: 'search medicine, note, or ml',
            hintStyle: AppTypography.sans(fontSize: 13, color: colors.textTertiary),
            prefixIcon: Icon(Icons.search_rounded, size: 18, color: colors.textTertiary),
            suffixIcon: viewModel.searchQuery.isNotEmpty
                ? IconButton(
                    icon: Icon(Icons.close_rounded, size: 17, color: colors.textTertiary),
                    tooltip: 'Clear search filter',
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: onClearSearch,
                  )
                : null,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Expanded(
                child: ActivityStatCell(
                  label: 'water (${viewModel.selectedRange})',
                  value: waterDisplay,
                  icon: Icons.water_drop_outlined,
                  accentColor: colors.slateBlue,
                ),
              ),
              Container(
                width: 1,
                height: 30,
                color: colors.textPrimary.withValues(alpha: 0.08),
              ),
              Expanded(
                child: ActivityStatCell(
                  label: 'taken',
                  value: '${viewModel.takenDoses}',
                  icon: Icons.check_rounded,
                  accentColor: colors.sage,
                ),
              ),
              Container(
                width: 1,
                height: 30,
                color: colors.textPrimary.withValues(alpha: 0.08),
              ),
              Expanded(
                child: ActivityStatCell(
                  label: 'adherence',
                  value: compliance != null ? '$compliance%' : '--',
                  icon: Icons.insights_rounded,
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
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ActivityFilterRow(
                label: 'range',
                chips: Wrap(
                  spacing: 4,
                  runSpacing: 0,
                  children: ['today', 'yesterday', 'this week', 'all time'].map((range) {
                    return ActivityFilterChipItem(
                      label: range,
                      isSelected: viewModel.selectedRange == range,
                      selectedColor: colors.slateBlue,
                      onTap: () => viewModel.setRange(range),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 6),
              ActivityFilterRow(
                label: 'type',
                chips: Wrap(
                  spacing: 4,
                  runSpacing: 0,
                  children: [
                    ActivityFilterChipItem(
                      label: 'all',
                      isSelected: viewModel.selectedType == 'all',
                      selectedColor: colors.sage,
                      onTap: () => viewModel.setType('all'),
                    ),
                    ActivityFilterChipItem(
                      label: 'water only',
                      isSelected: viewModel.selectedType == 'water only',
                      selectedColor: colors.slateBlue,
                      icon: Icons.water_drop_outlined,
                      onTap: () => viewModel.setType('water only'),
                    ),
                    ActivityFilterChipItem(
                      label: 'medicine only',
                      isSelected: viewModel.selectedType == 'medicine only',
                      selectedColor: colors.sage,
                      icon: Icons.medication_outlined,
                      onTap: () => viewModel.setType('medicine only'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              ActivityFilterRow(
                label: 'status',
                chips: Wrap(
                  spacing: 4,
                  runSpacing: 0,
                  children: [
                    ActivityFilterChipItem(
                      label: 'all status',
                      isSelected: viewModel.selectedStatus == 'all status',
                      selectedColor: colors.sage,
                      onTap: () => viewModel.setStatus('all status'),
                    ),
                    ActivityFilterChipItem(
                      label: 'taken',
                      isSelected: viewModel.selectedStatus == 'taken',
                      selectedColor: colors.sage,
                      icon: Icons.check_rounded,
                      onTap: () => viewModel.setStatus('taken'),
                    ),
                    ActivityFilterChipItem(
                      label: 'skipped',
                      isSelected: viewModel.selectedStatus == 'skipped',
                      selectedColor: colors.alertRed,
                      icon: Icons.close_rounded,
                      onTap: () => viewModel.setStatus('skipped'),
                    ),
                    ActivityFilterChipItem(
                      label: 'snoozed',
                      isSelected: viewModel.selectedStatus == 'snoozed',
                      selectedColor: colors.alertAmber,
                      icon: Icons.snooze_rounded,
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
