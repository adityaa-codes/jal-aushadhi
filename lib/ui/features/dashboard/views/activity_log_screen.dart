import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/tactile_pressable.dart';
import '../../../core/widgets/compact_chip.dart';
import '../view_models/dashboard_view_model.dart';
import '../../../../domain/models/medicine.dart';
import '../../../../domain/models/dose_log.dart';
import '../../../../domain/models/water_log.dart';
import '../../../../data/repositories/medicine_repository.dart';
import '../../../../data/repositories/water_repository.dart';

/// Unified representation of a logged event (water intake or dose event)
class ActivityLogItem {
  final String id;
  final DateTime timestamp;
  final bool isWater;
  final int? amountMl;
  final String? mealContext;
  final String? medicineId;
  final String? medicineName;
  final String? dosage;
  final String? unit;
  final String? action; // 'taken', 'snooze', 'skip'
  final String? notes;
  final String? instructions;

  ActivityLogItem({
    required this.id,
    required this.timestamp,
    required this.isWater,
    this.amountMl,
    this.mealContext,
    this.medicineId,
    this.medicineName,
    this.dosage,
    this.unit,
    this.action,
    this.notes,
    this.instructions,
  });

  String get searchCorpus {
    final buffer = StringBuffer();
    if (isWater) {
      buffer.write('water ${amountMl ?? 0}ml ${mealContext ?? ''} ');
    } else {
      buffer.write('${medicineName ?? ''} ${dosage ?? ''} ${unit ?? ''} ${action ?? ''} ${notes ?? ''} ${instructions ?? ''} ');
    }
    return buffer.toString().toLowerCase();
  }
}

class ActivityLogScreen extends StatefulWidget {
  final DashboardViewModel dashboardVm;
  final MedicineRepository? medRepo;
  final WaterRepository? waterRepo;

  const ActivityLogScreen({
    super.key,
    required this.dashboardVm,
    this.medRepo,
    this.waterRepo,
  });

  @override
  State<ActivityLogScreen> createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends State<ActivityLogScreen> {
  final TextEditingController _searchController = TextEditingController();

  // Active filter state
  String _selectedType = 'all'; // 'all', 'water only', 'medicine only'
  String _selectedStatus = 'all status'; // 'all status', 'taken', 'skipped', 'snoozed'
  String _selectedRange = 'today'; // 'today', 'yesterday', 'this week', 'all time'
  String _searchQuery = '';

  bool _isLoading = true;
  List<Medicine> _medicines = [];
  List<DoseLog> _allDoseLogs = [];
  List<WaterLog> _allWaterLogs = [];

  MedicineRepository get _medRepo => widget.medRepo ?? widget.dashboardVm.medRepo;
  WaterRepository get _waterRepo => widget.waterRepo ?? widget.dashboardVm.waterRepo;

  @override
  void initState() {
    super.initState();
    _medicines = List.of(widget.dashboardVm.upcomingMeds);
    _allDoseLogs = List.of(widget.dashboardVm.todayDoseLogs);
    _allWaterLogs = List.of(widget.dashboardVm.todayWaterLogs);
    if (_allDoseLogs.isNotEmpty || _allWaterLogs.isNotEmpty) {
      _isLoading = false;
    }
    loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> loadData() async {
    try {
      final meds = await _medRepo.getMedicines();
      final doseLogs = await _medRepo.getAllDoseLogs();
      final waterLogs = await _waterRepo.getAllLogs();

      if (mounted) {
        setState(() {
          _medicines = meds;
          _allDoseLogs = doseLogs;
          _allWaterLogs = waterLogs;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _resetFilters() {
    setState(() {
      _selectedType = 'all';
      _selectedStatus = 'all status';
      _selectedRange = 'today';
      _searchQuery = '';
      _searchController.clear();
    });
  }

  bool get _hasActiveFilters {
    return _selectedType != 'all' ||
        _selectedStatus != 'all status' ||
        _selectedRange != 'today' ||
        _searchQuery.isNotEmpty;
  }

  List<ActivityLogItem> _buildUnifiedList() {
    final medMap = {for (final m in _medicines) m.id: m};
    final list = <ActivityLogItem>[];

    for (final dl in _allDoseLogs) {
      final med = medMap[dl.medicineId];
      list.add(ActivityLogItem(
        id: dl.id,
        timestamp: dl.timestamp,
        isWater: false,
        medicineId: dl.medicineId,
        medicineName: dl.medicineName,
        dosage: dl.dosage,
        unit: dl.unit,
        action: dl.action,
        notes: dl.notes,
        instructions: med?.instructions,
      ));
    }

    for (final wl in _allWaterLogs) {
      list.add(ActivityLogItem(
        id: wl.id,
        timestamp: wl.timestamp,
        isWater: true,
        amountMl: wl.amountMl,
        mealContext: wl.mealContext,
      ));
    }

    list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return list;
  }

  bool _matchesDateRange(DateTime ts, String range) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final tomorrowStart = todayStart.add(const Duration(days: 1));
    final yesterdayStart = todayStart.subtract(const Duration(days: 1));
    final weekStart = todayStart.subtract(const Duration(days: 6));

    switch (range) {
      case 'today':
        return (ts.isAfter(todayStart) || ts.isAtSameMomentAs(todayStart)) && ts.isBefore(tomorrowStart);
      case 'yesterday':
        return (ts.isAfter(yesterdayStart) || ts.isAtSameMomentAs(yesterdayStart)) && ts.isBefore(todayStart);
      case 'this week':
        return (ts.isAfter(weekStart) || ts.isAtSameMomentAs(weekStart)) && ts.isBefore(tomorrowStart);
      case 'all time':
      default:
        return true;
    }
  }

  List<ActivityLogItem> _getFilteredItems(List<ActivityLogItem> all) {
    return all.where((item) {
      // 1. Date Range
      if (!_matchesDateRange(item.timestamp, _selectedRange)) {
        return false;
      }

      // 2. Type Filter
      if (_selectedType == 'water only' && !item.isWater) {
        return false;
      }
      if (_selectedType == 'medicine only' && item.isWater) {
        return false;
      }

      // 3. Action / Status Filter
      if (_selectedStatus != 'all status') {
        if (item.isWater) {
          return false;
        }
        final itemAction = item.action?.toLowerCase();
        if (_selectedStatus == 'taken' && itemAction != 'taken') {
          return false;
        }
        if (_selectedStatus == 'skipped' && itemAction != 'skip' && itemAction != 'skipped') {
          return false;
        }
        if (_selectedStatus == 'snoozed' && itemAction != 'snooze' && itemAction != 'snoozed') {
          return false;
        }
      }

      // 4. Search Query
      if (_searchQuery.isNotEmpty) {
        if (!item.searchCorpus.contains(_searchQuery)) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  Future<void> _handleUndoWater(ActivityLogItem item) async {
    await _waterRepo.deleteWaterLog(item.id);
    await loadData();
    await widget.dashboardVm.loadDashboard();
    if (mounted) {
      AppFeedback.show(
        context,
        message: 'log removed (-${item.amountMl ?? 0}ml)',
        accentColor: AppColors.slateBlue,
      );
    }
  }

  Future<void> _handleUndoDose(ActivityLogItem item) async {
    final med = _medicines.cast<Medicine?>().firstWhere(
          (m) => m?.id == item.medicineId,
          orElse: () => null,
        );

    final now = DateTime.now();
    final isToday = item.timestamp.year == now.year &&
        item.timestamp.month == now.month &&
        item.timestamp.day == now.day;

    if (med != null && isToday) {
      await widget.dashboardVm.toggleDose(med, item.action ?? 'taken');
    } else {
      await _medRepo.deleteDoseLog(
        item.id,
        medicineId: item.medicineId,
        action: item.action,
        notes: item.notes,
      );
    }

    await loadData();
    await widget.dashboardVm.loadDashboard();
    if (mounted) {
      AppFeedback.show(
        context,
        message: '↺ ${item.medicineName ?? "dose"} cleared',
        accentColor: AppColors.sage,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeController.instance,
      builder: (context, _) {
        final allItems = _buildUnifiedList();
        final filteredItems = _getFilteredItems(allItems);

        // Calculate summary stats for the current date range / filtered view
        final rangeItems = allItems.where((i) => _matchesDateRange(i.timestamp, _selectedRange)).toList();
        final totalWaterMl = rangeItems
            .where((i) => i.isWater)
            .fold<int>(0, (sum, i) => sum + (i.amountMl ?? 0));
        final takenDoses = rangeItems
            .where((i) => !i.isWater && i.action?.toLowerCase() == 'taken')
            .length;
        final skippedDoses = rangeItems
            .where((i) => !i.isWater && (i.action?.toLowerCase() == 'skip' || i.action?.toLowerCase() == 'skipped'))
            .length;
        final totalScheduledDoses = takenDoses + skippedDoses;
        final complianceRate = totalScheduledDoses > 0
            ? ((takenDoses / totalScheduledDoses) * 100).round()
            : (takenDoses > 0 ? 100 : 100);

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: _buildAppBar(filteredItems.length),
          body: SafeArea(
            child: RefreshIndicator(
              color: AppColors.slateBlue,
              backgroundColor: AppColors.surface,
              onRefresh: () async {
                await loadData();
                await widget.dashboardVm.loadDashboard();
              },
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                children: [
                  // 1. Search Bar
                  _buildSearchBar(),
                  const SizedBox(height: 12),

                  // 2. Summary Stats Bar
                  _buildSummaryStatsBar(
                    totalWaterMl: totalWaterMl,
                    takenDoses: takenDoses,
                    complianceRate: complianceRate,
                  ),
                  const SizedBox(height: 12),

                  // 3. Filter Chips Section
                  _buildFilterChipsSection(),
                  const SizedBox(height: 14),

                  // 4. Timeline Entries List or Empty State
                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else if (filteredItems.isEmpty)
                    _buildEmptyState()
                  else
                    ...filteredItems.map((item) => _buildTimelineTile(item)),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(int totalCount) {
    return AppBar(
      backgroundColor: AppColors.surface,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: Semantics(
        label: 'Back',
        button: true,
        child: IconButton(
          icon: Icon(Icons.arrow_back, color: AppColors.textPrimary, size: 20),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('intake log', style: AppTypography.headlineMedium),
          Text(
            '$totalCount entries · $_selectedRange',
            style: AppTypography.mono(fontSize: 11.5, color: AppColors.textSecondary),
          ),
        ],
      ),
      actions: [
        if (_hasActiveFilters)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Tooltip(
              message: 'Clear all active filters',
              child: Semantics(
                label: 'Clear all active filters',
                button: true,
                child: TactilePressable(
                  onTap: _resetFilters,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppColors.border),
                    ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.filter_alt_off, size: 12, color: AppColors.alertAmber),
                          const SizedBox(width: 4),
                          Text(
                            'clear',
                            style: AppTypography.mono(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.alertAmber,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: AppColors.border),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (val) {
          setState(() {
            _searchQuery = val.trim().toLowerCase();
          });
        },
        style: AppTypography.mono(fontSize: 13, color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: 'search medicine, note, or amount...',
          hintStyle: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary),
          prefixIcon: Icon(Icons.search, size: 17, color: AppColors.textTertiary),
          suffixIcon: _searchController.text.isNotEmpty
              ? Semantics(
                  label: 'Clear search query',
                  button: true,
                  child: IconButton(
                    icon: Icon(Icons.close, size: 16, color: AppColors.textTertiary),
                    tooltip: 'Clear search filter',
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  ),
                )
              : null,
          border: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        ),
      ),
    );
  }

  Widget _buildSummaryStatsBar({
    required int totalWaterMl,
    required int takenDoses,
    required int complianceRate,
  }) {
    final waterDisplay = '${NumberFormat('#,###').format(totalWaterMl)}ml';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildStatCell(
              label: 'water ($_selectedRange)',
              value: waterDisplay,
              icon: Icons.water_drop_outlined,
              accentColor: AppColors.slateBlue,
            ),
          ),
          Container(width: 1, height: 32, color: AppColors.border.withValues(alpha: 0.6)),
          Expanded(
            child: _buildStatCell(
              label: 'doses taken',
              value: '$takenDoses',
              icon: Icons.check,
              accentColor: AppColors.sage,
            ),
          ),
          Container(width: 1, height: 32, color: AppColors.border.withValues(alpha: 0.6)),
          Expanded(
            child: _buildStatCell(
              label: 'compliance',
              value: '$complianceRate%',
              icon: Icons.insights,
              accentColor: complianceRate >= 80 ? AppColors.sage : AppColors.alertAmber,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCell({
    required String label,
    required String value,
    required IconData icon,
    required Color accentColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 12, color: accentColor),
            const SizedBox(width: 4),
            Text(
              value,
              style: AppTypography.mono(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label.toLowerCase(),
          style: AppTypography.mono(
            fontSize: 10.5,
            color: AppColors.textTertiary,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildFilterChipsSection() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Date Range Filter
          Row(
            children: [
              SizedBox(
                width: 50,
                child: Text('range', style: AppTypography.mono(fontSize: 11, color: AppColors.textTertiary)),
              ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildChip(
                        label: 'today',
                        isSelected: _selectedRange == 'today',
                        selectedColor: AppColors.slateBlue,
                        onTap: () => setState(() => _selectedRange = 'today'),
                      ),
                      const SizedBox(width: 6),
                      _buildChip(
                        label: 'yesterday',
                        isSelected: _selectedRange == 'yesterday',
                        selectedColor: AppColors.slateBlue,
                        onTap: () => setState(() => _selectedRange = 'yesterday'),
                      ),
                      const SizedBox(width: 6),
                      _buildChip(
                        label: 'this week',
                        isSelected: _selectedRange == 'this week',
                        selectedColor: AppColors.slateBlue,
                        onTap: () => setState(() => _selectedRange = 'this week'),
                      ),
                      const SizedBox(width: 6),
                      _buildChip(
                        label: 'all time',
                        isSelected: _selectedRange == 'all time',
                        selectedColor: AppColors.slateBlue,
                        onTap: () => setState(() => _selectedRange = 'all time'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Row 2: Type Filter
          Row(
            children: [
              SizedBox(
                width: 50,
                child: Text('type', style: AppTypography.mono(fontSize: 11, color: AppColors.textTertiary)),
              ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildChip(
                        label: 'all',
                        isSelected: _selectedType == 'all',
                        selectedColor: AppColors.sage,
                        onTap: () => setState(() => _selectedType = 'all'),
                      ),
                      const SizedBox(width: 6),
                      _buildChip(
                        label: 'water only',
                        isSelected: _selectedType == 'water only',
                        selectedColor: AppColors.slateBlue,
                        icon: Icons.water_drop_outlined,
                        onTap: () {
                          setState(() {
                            _selectedType = 'water only';
                            _selectedStatus = 'all status'; // Status doesn't apply to water
                          });
                        },
                      ),
                      const SizedBox(width: 6),
                      _buildChip(
                        label: 'medicine only',
                        isSelected: _selectedType == 'medicine only',
                        selectedColor: AppColors.sage,
                        icon: Icons.medication_outlined,
                        onTap: () => setState(() => _selectedType = 'medicine only'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Row 3: Status / Action Filter
          Row(
            children: [
              SizedBox(
                width: 50,
                child: Text('status', style: AppTypography.mono(fontSize: 11, color: AppColors.textTertiary)),
              ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildChip(
                        label: 'all status',
                        isSelected: _selectedStatus == 'all status',
                        selectedColor: AppColors.sage,
                        onTap: () => setState(() => _selectedStatus = 'all status'),
                      ),
                      const SizedBox(width: 6),
                      _buildChip(
                        label: 'taken',
                        isSelected: _selectedStatus == 'taken',
                        selectedColor: AppColors.sage,
                        icon: Icons.check,
                        onTap: () {
                          setState(() {
                            _selectedStatus = 'taken';
                            if (_selectedType == 'water only') _selectedType = 'all';
                          });
                        },
                      ),
                      const SizedBox(width: 6),
                      _buildChip(
                        label: 'skipped',
                        isSelected: _selectedStatus == 'skipped',
                        selectedColor: AppColors.alertRed,
                        icon: Icons.close,
                        onTap: () {
                          setState(() {
                            _selectedStatus = 'skipped';
                            if (_selectedType == 'water only') _selectedType = 'all';
                          });
                        },
                      ),
                      const SizedBox(width: 6),
                      _buildChip(
                        label: 'snoozed',
                        isSelected: _selectedStatus == 'snoozed',
                        selectedColor: AppColors.alertAmber,
                        icon: Icons.snooze,
                        onTap: () {
                          setState(() {
                            _selectedStatus = 'snoozed';
                            if (_selectedType == 'water only') _selectedType = 'all';
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    Color? selectedColor,
    IconData? icon,
  }) {
    return Semantics(
      label: 'Filter $label',
      selected: isSelected,
      button: true,
      child: Tooltip(
        message: 'Filter: $label',
        child: CompactChip(
          label: label,
          isSelected: isSelected,
          onTap: onTap,
          selectedColor: selectedColor,
          icon: icon,
        ),
      ),
    );
  }

  Widget _buildTimelineTile(ActivityLogItem item) {
    final isMultiDay = _selectedRange != 'today';
    final timeStr = isMultiDay
        ? DateFormat('MMM d · HH:mm').format(item.timestamp).toLowerCase()
        : DateFormat('HH:mm').format(item.timestamp);

    Color accentColor;
    IconData iconData;

    if (item.isWater) {
      accentColor = AppColors.slateBlue;
      iconData = Icons.water_drop_outlined;
    } else {
      switch (item.action?.toLowerCase()) {
        case 'taken':
          accentColor = AppColors.sage;
          iconData = Icons.check;
          break;
        case 'snooze':
        case 'snoozed':
          accentColor = AppColors.alertAmber;
          iconData = Icons.snooze;
          break;
        case 'skip':
        case 'skipped':
        default:
          accentColor = AppColors.alertRed;
          iconData = Icons.close;
          break;
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.8)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Icon Box
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: accentColor.withValues(alpha: 0.4)),
            ),
            alignment: Alignment.center,
            child: Icon(iconData, size: 15, color: accentColor),
          ),
          const SizedBox(width: 10),

          // Event Description
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      timeStr,
                      style: AppTypography.mono(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textTertiary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        item.isWater ? 'water' : (item.action ?? 'dose'),
                        style: AppTypography.mono(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: accentColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  item.isWater
                      ? '+${item.amountMl ?? 0}ml water'
                      : (item.medicineName ?? 'medicine'),
                  style: AppTypography.mono(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (item.isWater && item.mealContext != null)
                  Text(
                    '${item.mealContext}',
                    style: AppTypography.sans(fontSize: 12, color: AppColors.textSecondary),
                  )
                else if (!item.isWater) ...[
                  Row(
                    children: [
                      if (item.dosage != null && item.unit != null)
                        Text(
                          '${item.dosage} ${item.unit}',
                          style: AppTypography.mono(fontSize: 11.5, color: AppColors.textSecondary),
                        ),
                      if (item.notes != null && item.notes!.isNotEmpty) ...[
                        Text(' · ', style: AppTypography.mono(fontSize: 11, color: AppColors.textTertiary)),
                        Expanded(
                          child: Text(
                            item.notes!,
                            style: AppTypography.sans(fontSize: 12, color: AppColors.textSecondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ] else if (item.instructions != null && item.instructions!.isNotEmpty) ...[
                        Text(' · ', style: AppTypography.mono(fontSize: 11, color: AppColors.textTertiary)),
                        Expanded(
                          child: Text(
                            item.instructions!,
                            style: AppTypography.sans(fontSize: 12, color: AppColors.textSecondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Undo / Delete Button
          Tooltip(
            message: 'Undo entry',
            child: Semantics(
              label: 'Undo entry for ${item.isWater ? "${item.amountMl}ml water" : (item.medicineName ?? "medicine")}',
              button: true,
              child: TactilePressable(
                scaleFactor: 0.88,
                onTap: () => item.isWater ? _handleUndoWater(item) : _handleUndoDose(item),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.undo, size: 12, color: AppColors.textTertiary),
                      const SizedBox(width: 4),
                      Text(
                        'undo',
                        style: AppTypography.mono(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
            ),
            child: Icon(Icons.history_toggle_off, size: 22, color: AppColors.textTertiary),
          ),
          const SizedBox(height: 12),
          Text(
            'no intake entries found',
            style: AppTypography.mono(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _hasActiveFilters
                ? 'no logs match the active filter criteria'
                : 'no intake recorded for $_selectedRange',
            style: AppTypography.sans(fontSize: 12.5, color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
          if (_hasActiveFilters) ...[
            const SizedBox(height: 14),
            Tooltip(
              message: 'Reset all active filters',
              child: Semantics(
                label: 'Reset all active filters',
                button: true,
                child: TactilePressable(
                  onTap: _resetFilters,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    constraints: const BoxConstraints(minHeight: 44),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppColors.border),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'reset all filters',
                      style: AppTypography.mono(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
