import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/tactile_pressable.dart';
import '../../medicine/views/doctor_summary_screen.dart';
import '../view_models/activity_log_view_model.dart';
import '../view_models/dashboard_view_model.dart';
import 'widgets/activity_filter_panel.dart';
import 'widgets/activity_timeline_tile.dart';

export '../view_models/activity_log_view_model.dart' show ActivityLogItem;

class ActivityLogScreen extends StatefulWidget {
  final DashboardViewModel dashboardVm;
  final ActivityLogViewModel? viewModel;

  const ActivityLogScreen({
    super.key,
    required this.dashboardVm,
    this.viewModel,
  });

  @override
  State<ActivityLogScreen> createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends State<ActivityLogScreen> {
  final TextEditingController _searchController = TextEditingController();
  late final ActivityLogViewModel _viewModel;
  late final bool _ownsViewModel;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel = widget.viewModel ?? widget.dashboardVm.createActivityLogViewModel();
    if (!_viewModel.hasLoaded) {
      _viewModel.loadData();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (_ownsViewModel) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  void _resetFilters() {
    _searchController.clear();
    _viewModel.resetFilters();
  }

  Future<void> _handleUndoWater(ActivityLogItem item) async {
    await _viewModel.deleteWaterEntry(item);
    await widget.dashboardVm.loadDashboard();
    if (!mounted) return;
    final colors = AppColors.of(context);
    AppFeedback.show(
      context,
      message: 'log removed (-${item.amountMl ?? 0}ml)',
      accentColor: colors.slateBlue,
    );
  }

  Future<void> _handleUndoDose(ActivityLogItem item) async {
    final deleted = await _viewModel.deleteDoseEntry(item);
    if (!deleted) return;
    await widget.dashboardVm.loadDashboard();
    if (!mounted) return;
    final colors = AppColors.of(context);
    AppFeedback.show(
      context,
      message: '↺ ${item.medicineName ?? "dose"} cleared',
      accentColor: colors.sage,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final colors = AppColors.of(context);
        final filteredItems = _viewModel.filteredItems;

        return Scaffold(
          backgroundColor: colors.background,
          appBar: _buildAppBar(colors, filteredItems.length),
          body: SafeArea(
            child: RefreshIndicator(
              color: colors.slateBlue,
              backgroundColor: colors.surface,
              onRefresh: () async {
                await _viewModel.loadData();
                await widget.dashboardVm.loadDashboard();
              },
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                children: [
                  if (_viewModel.errorMessage != null) ...[
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: colors.alertRedMuted,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: colors.alertRed.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Text(
                          _viewModel.errorMessage!,
                          style: AppTypography.mono(
                            fontSize: 12,
                            color: colors.alertRed,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  ActivityFilterPanel(
                    viewModel: _viewModel,
                    searchController: _searchController,
                    onClearSearch: () {
                      _searchController.clear();
                      _viewModel.setSearchQuery('');
                    },
                  ),
                  const SizedBox(height: 14),
                  if (_viewModel.isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          semanticsLabel: 'Loading activity logs',
                        ),
                      ),
                    )
                  else if (filteredItems.isEmpty)
                    ActivityEmptyState(
                      hasActiveFilters: _viewModel.hasActiveFilters,
                      selectedRange: _viewModel.selectedRange,
                      onResetFilters: _resetFilters,
                    )
                  else
                    ...filteredItems.map(
                      (item) => ActivityTimelineTile(
                        item: item,
                        showDatePrefix: _viewModel.selectedRange != 'today',
                        onUndo: () => item.isWater
                            ? _handleUndoWater(item)
                            : _handleUndoDose(item),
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

  PreferredSizeWidget _buildAppBar(AppColorTokens colors, int totalCount) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    return AppBar(
      backgroundColor: colors.surface,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: textScale > 1.3 ? 52 * textScale : kToolbarHeight,
      leading: IconButton(
        icon: Icon(Icons.arrow_back, color: colors.textPrimary, size: 20),
        tooltip: 'Back',
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              'intake log',
              maxLines: textScale > 1.3 ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.headlineMedium.copyWith(
                color: colors.textPrimary,
              ),
            ),
          ),
          Text(
            '$totalCount entries · ${_viewModel.selectedRange}',
            maxLines: textScale > 1.3 ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.mono(
              fontSize: 11.5,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'doctor pdf',
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          onPressed: () {
            Navigator.push<void>(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const DoctorSummaryScreen(),
              ),
            );
          },
          icon: Icon(
            Icons.picture_as_pdf_outlined,
            size: 19,
            color: colors.textSecondary,
          ),
        ),
        if (_viewModel.hasActiveFilters)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Tooltip(
              message: 'Clear all active filters',
              excludeFromSemantics: true,
              child: TactilePressable(
                semanticLabel: 'Clear all active filters',
                onTap: _resetFilters,
                child: Container(
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.filter_alt_off,
                        size: 12,
                        color: colors.alertAmber,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'clear',
                        style: AppTypography.mono(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: colors.alertAmber,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: colors.border),
      ),
    );
  }
}
