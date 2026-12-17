import 'package:flutter/foundation.dart';
import '../../../../data/repositories/medicine_repository.dart';
import '../../../../data/repositories/water_repository.dart';
import '../../../../domain/models/dose_log.dart';
import '../../../../domain/models/medicine.dart';
import '../../../../domain/models/water_log.dart';

/// Unified representation of a logged intake event (water intake or medication dose).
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
  final String? action;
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
      buffer.write(
        '${medicineName ?? ''} ${dosage ?? ''} ${unit ?? ''} ${action ?? ''} ${notes ?? ''} ${instructions ?? ''} ',
      );
    }
    return buffer.toString().toLowerCase();
  }
}

/// Manages unified timeline loading, date-range metrics, and cached filtering for ActivityLogScreen.
class ActivityLogViewModel extends ChangeNotifier {
  final MedicineRepository _medRepo;
  final WaterRepository _waterRepo;

  String _selectedType = 'all';
  String _selectedStatus = 'all status';
  String _selectedRange = 'today';
  String _searchQuery = '';
  bool _isLoading = true;
  bool _disposed = false;

  List<Medicine> _medicines = [];
  List<DoseLog> _allDoseLogs = [];
  List<WaterLog> _allWaterLogs = [];
  List<ActivityLogItem> _allItems = [];
  List<ActivityLogItem> _filteredItems = [];

  int _totalWaterMl = 0;
  int _takenDoses = 0;
  int? _complianceRate;

  ActivityLogViewModel({
    required MedicineRepository medRepo,
    required WaterRepository waterRepo,
    List<Medicine> initialMedicines = const [],
    List<DoseLog> initialDoseLogs = const [],
    List<WaterLog> initialWaterLogs = const [],
  })  : _medRepo = medRepo,
        _waterRepo = waterRepo,
        _medicines = List.of(initialMedicines),
        _allDoseLogs = List.of(initialDoseLogs),
        _allWaterLogs = List.of(initialWaterLogs) {
    if (_allDoseLogs.isNotEmpty || _allWaterLogs.isNotEmpty) {
      _isLoading = false;
    }
    _rebuildUnifiedAndFilter();
  }

  String get selectedType => _selectedType;
  String get selectedStatus => _selectedStatus;
  String get selectedRange => _selectedRange;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;
  List<ActivityLogItem> get filteredItems => _filteredItems;
  int get totalWaterMl => _totalWaterMl;
  int get takenDoses => _takenDoses;
  int? get complianceRate => _complianceRate;

  bool get hasActiveFilters {
    return _selectedType != 'all' ||
        _selectedStatus != 'all status' ||
        _selectedRange != 'today' ||
        _searchQuery.isNotEmpty;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> loadData() async {
    try {
      final meds = await _medRepo.getMedicines();
      final doseLogs = await _medRepo.getAllDoseLogs();
      final waterLogs = await _waterRepo.getAllLogs();

      _medicines = meds;
      _allDoseLogs = doseLogs;
      _allWaterLogs = waterLogs;
      _rebuildUnifiedAndFilter();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('ActivityLogViewModel.loadData failed: $e');
      }
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  void setRange(String range) {
    if (_selectedRange == range) return;
    _selectedRange = range;
    _applyFilters();
    _safeNotify();
  }

  void setType(String type) {
    _selectedType = type;
    if (type == 'water only') {
      _selectedStatus = 'all status';
    }
    _applyFilters();
    _safeNotify();
  }

  void setStatus(String status) {
    _selectedStatus = status;
    if (status != 'all status' && _selectedType == 'water only') {
      _selectedType = 'all';
    }
    _applyFilters();
    _safeNotify();
  }

  void setSearchQuery(String query) {
    final normalized = query.trim().toLowerCase();
    if (_searchQuery == normalized) return;
    _searchQuery = normalized;
    _applyFilters();
    _safeNotify();
  }

  void resetFilters() {
    _selectedType = 'all';
    _selectedStatus = 'all status';
    _selectedRange = 'today';
    _searchQuery = '';
    _applyFilters();
    _safeNotify();
  }

  Future<void> deleteWaterEntry(ActivityLogItem item) async {
    await _waterRepo.deleteWaterLog(item.id);
    await loadData();
  }

  void _rebuildUnifiedAndFilter() {
    final medMap = {for (final m in _medicines) m.id: m};
    final list = <ActivityLogItem>[];

    for (final dl in _allDoseLogs) {
      final med = medMap[dl.medicineId];
      list.add(
        ActivityLogItem(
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
        ),
      );
    }

    for (final wl in _allWaterLogs) {
      list.add(
        ActivityLogItem(
          id: wl.id,
          timestamp: wl.timestamp,
          isWater: true,
          amountMl: wl.amountMl,
          mealContext: wl.mealContext,
        ),
      );
    }

    list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    _allItems = list;
    _applyFilters();
  }

  void _applyFilters() {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final tomorrowStart = todayStart.add(const Duration(days: 1));
    final yesterdayStart = todayStart.subtract(const Duration(days: 1));
    final weekStart = todayStart.subtract(const Duration(days: 6));

    bool matchesRange(DateTime ts) {
      switch (_selectedRange) {
        case 'today':
          return !ts.isBefore(todayStart) && ts.isBefore(tomorrowStart);
        case 'yesterday':
          return !ts.isBefore(yesterdayStart) && ts.isBefore(todayStart);
        case 'this week':
          return !ts.isBefore(weekStart) && ts.isBefore(tomorrowStart);
        case 'all time':
        default:
          return true;
      }
    }

    int waterSum = 0;
    int takenCount = 0;
    int skippedCount = 0;
    final visible = <ActivityLogItem>[];

    for (final item in _allItems) {
      if (!matchesRange(item.timestamp)) continue;

      if (item.isWater) {
        waterSum += item.amountMl ?? 0;
      } else {
        final act = item.action?.toLowerCase();
        if (act == 'taken') {
          takenCount++;
        } else if (act == 'skip' || act == 'skipped') {
          skippedCount++;
        }
      }

      if (_selectedType == 'water only' && !item.isWater) continue;
      if (_selectedType == 'medicine only' && item.isWater) continue;

      if (_selectedStatus != 'all status') {
        if (item.isWater) continue;
        final itemAction = item.action?.toLowerCase();
        if (_selectedStatus == 'taken' && itemAction != 'taken') continue;
        if (_selectedStatus == 'skipped' &&
            itemAction != 'skip' &&
            itemAction != 'skipped') {
          continue;
        }
        if (_selectedStatus == 'snoozed' &&
            itemAction != 'snooze' &&
            itemAction != 'snoozed') {
          continue;
        }
      }

      if (_searchQuery.isNotEmpty && !item.searchCorpus.contains(_searchQuery)) {
        continue;
      }

      visible.add(item);
    }

    final totalScheduledDoses = takenCount + skippedCount;
    _totalWaterMl = waterSum;
    _takenDoses = takenCount;
    _complianceRate = totalScheduledDoses > 0
        ? ((takenCount / totalScheduledDoses) * 100).round()
        : null;
    _filteredItems = visible;
  }
}
