import 'package:flutter/foundation.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../../data/repositories/medicine_repository.dart';
import '../../../../data/repositories/water_repository.dart';
import '../../../../domain/models/dose_log.dart';
import '../../../../domain/models/medicine.dart';
import '../../../../domain/models/water_log.dart';
import '../../../../domain/use_cases/log_water_use_case.dart';
import '../../../../domain/use_cases/undo_dose_use_case.dart';
import '../../../../domain/utils/adherence_calculator.dart';
import '../../../../domain/utils/calendar_date.dart';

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
  final LogWaterUseCase? _logWaterUseCase;
  final UndoDoseUseCase _undoDoseUseCase;
  static const AdherenceCalculator _adherenceCalculator = AdherenceCalculator();

  String _selectedType = 'all';
  String _selectedStatus = 'all status';
  String _selectedRange = 'today';
  String _searchQuery = '';
  bool _isLoading = true;
  bool _hasLoaded = false;
  String? _errorMessage;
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
    AppDependencies? dependencies,
    MedicineRepository? medRepo,
    WaterRepository? waterRepo,
    LogWaterUseCase? logWaterUseCase,
    UndoDoseUseCase? undoDoseUseCase,
    List<Medicine> initialMedicines = const [],
    List<DoseLog> initialDoseLogs = const [],
    List<WaterLog> initialWaterLogs = const [],
  })  : _medRepo = medRepo ?? dependencies!.medicineRepo,
        _waterRepo = waterRepo ?? dependencies!.waterRepo,
        _logWaterUseCase = logWaterUseCase ?? dependencies?.logWaterUseCase,
        _undoDoseUseCase = undoDoseUseCase ??
            dependencies?.undoDoseUseCase ??
            UndoDoseUseCase(medRepo: medRepo ?? dependencies!.medicineRepo),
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
  bool get hasLoaded => _hasLoaded;
  String? get errorMessage => _errorMessage;
  List<ActivityLogItem> get filteredItems => _filteredItems;
  int get totalWaterMl => _totalWaterMl;
  int get takenDoses => _takenDoses;
  int? get complianceRate => _complianceRate;

  bool isUndoing(String id) => _undoDoseUseCase.isInFlight(id);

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
    _errorMessage = null;
    try {
      final results = await Future.wait<Object?>([
        _medRepo.getMedicines(),
        _medRepo.getAllDoseLogs(),
        _waterRepo.getAllLogs(),
      ]);

      _medicines = results[0]! as List<Medicine>;
      _allDoseLogs = results[1]! as List<DoseLog>;
      _allWaterLogs = results[2]! as List<WaterLog>;
      _hasLoaded = true;
      _rebuildUnifiedAndFilter();
    } catch (e) {
      _errorMessage = 'failed to load activity logs: $e';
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
    _errorMessage = null;
    try {
      if (_logWaterUseCase != null) {
        await _logWaterUseCase.deleteWaterLog(item.id);
      } else {
        await _waterRepo.deleteWaterLog(item.id);
      }
      await loadData();
    } catch (e) {
      _errorMessage = 'failed to delete water log: $e';
      _safeNotify();
    }
  }

  Future<bool> deleteDoseEntry(ActivityLogItem item) async {
    _errorMessage = null;
    try {
      final deleted = await _undoDoseUseCase.execute(item.id);
      if (deleted) {
        await loadData();
      }
      return deleted;
    } catch (e) {
      _errorMessage = 'failed to revert dose log: $e';
      _safeNotify();
      return false;
    }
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
    final todayStart = CalendarDate.startOfDay(now);
    final tomorrowStart = CalendarDate.addDays(todayStart, 1);
    final yesterdayStart = CalendarDate.addDays(todayStart, -1);
    final weekStart = CalendarDate.addDays(todayStart, -6);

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
    final visible = <ActivityLogItem>[];

    for (final item in _allItems) {
      if (!matchesRange(item.timestamp)) continue;

      if (item.isWater) {
        waterSum += item.amountMl ?? 0;
      } else if (item.action?.toLowerCase() == 'taken') {
        takenCount++;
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

    final (rangeStart, rangeEnd) = switch (_selectedRange) {
      'today' => (todayStart, tomorrowStart),
      'yesterday' => (yesterdayStart, todayStart),
      'this week' => (weekStart, tomorrowStart),
      _ => (_earliestTimestamp(todayStart), tomorrowStart),
    };
    final adherence = _adherenceCalculator.calculate(
      medicines: _medicines,
      doseLogs: _allDoseLogs,
      rangeStart: rangeStart,
      rangeEndExclusive: rangeEnd,
      referenceTime: now,
    );

    _totalWaterMl = waterSum;
    _takenDoses = takenCount;
    _complianceRate = adherence.percentage;
    _filteredItems = visible;
  }

  DateTime _earliestTimestamp(DateTime fallback) {
    DateTime earliest = fallback;
    for (final m in _medicines) {
      final start = CalendarDate.startOfDay(m.createdAt);
      if (start.isBefore(earliest)) earliest = start;
    }
    for (final l in _allDoseLogs) {
      final start = CalendarDate.startOfDay(l.timestamp);
      if (start.isBefore(earliest)) earliest = start;
    }
    return earliest;
  }
}
