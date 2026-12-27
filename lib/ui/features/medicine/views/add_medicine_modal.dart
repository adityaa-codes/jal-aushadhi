import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';
import '../../../../domain/models/medicine.dart';
import '../../../../domain/models/user_settings.dart';
import '../../../../domain/utils/meal_anchor.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/compact_chip.dart';
import '../../../core/widgets/medicine_format_icon.dart';
import '../../../core/widgets/themed_time_picker.dart';
import '../../../core/widgets/vibration_scope.dart';
import 'widgets/medicine_form_schedule_section.dart';
import 'widgets/medicine_more_options_card.dart';
import 'widgets/medicine_schedule_card.dart';

/// Backwards-compatible alias preserved for tests and callers referencing AddMedicineModal.
typedef AddMedicineModal = MedicineFormModal;

/// Calm 1-screen v2 add/edit medicine sheet delegating schedule and advanced sections to focused cards.
class MedicineFormModal extends StatefulWidget {
  final Medicine? initialMedicine;
  final UserSettings? userSettings;
  final FutureOr<void> Function(Medicine) onSave;
  final FutureOr<void> Function(List<Medicine>)? onSaveMany;

  const MedicineFormModal({
    super.key,
    this.initialMedicine,
    this.userSettings,
    required this.onSave,
    this.onSaveMany,
  });

  static Future<void> show(
    BuildContext context, {
    Medicine? initialMedicine,
    UserSettings? userSettings,
    required FutureOr<void> Function(Medicine) onSave,
    FutureOr<void> Function(List<Medicine>)? onSaveMany,
  }) {
    final colors = AppColors.of(context);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => MedicineFormModal(
        initialMedicine: initialMedicine,
        userSettings: userSettings,
        onSave: onSave,
        onSaveMany: onSaveMany,
      ),
    );
  }

  @override
  State<MedicineFormModal> createState() => _MedicineFormModalState();
}

class _MedicineFormModalState extends State<MedicineFormModal> {
  final _nameController = TextEditingController();
  final _dosageController = TextEditingController();
  final _instructionsController = TextEditingController();
  final _scrollController = ScrollController();
  final _moreOptionsKey = GlobalKey();
  final _nameFocusNode = FocusNode();
  final _dosageFocusNode = FocusNode();

  String? _nameError;
  String? _dosageError;
  String? _saveError;
  bool _isSaving = false;
  bool _showMoreOptions = false;

  String _format = Medicine.formats.first;
  String _unit = defaultUnitForFormat(Medicine.formats.first);
  MealAnchor? _mealAnchor = MealAnchor.afterBreakfast;
  Set<MealAnchor> _selectedAnchors = {MealAnchor.afterBreakfast};
  List<String> _customTimes = [];
  late String _scheduledTime;
  String _foodTiming = MealAnchor.afterBreakfast.defaultFoodTiming;
  String _frequency = Medicine.freqDaily;
  bool _isCustomDaysMode = false;
  Set<int> _customWeekdays = {DateTime.monday, DateTime.wednesday, DateTime.friday};
  int _currentStock = 30;
  int _refillThreshold = 7;
  bool _isCritical = false;

  UserSettings get _settings => widget.userSettings ?? const UserSettings();
  bool get _isEditing => widget.initialMedicine != null;
  bool get _isAsNeeded =>
      !_isCustomDaysMode && _frequency == Medicine.freqAsNeeded;
  int get _selectedScheduleCount =>
      (_isEditing || _isAsNeeded) ? 1 : (_selectedAnchors.length + _customTimes.length);

  @override
  void initState() {
    super.initState();
    final med = widget.initialMedicine;
    if (med != null) {
      _nameController.text = med.name;
      _dosageController.text = med.hasExplicitDose ? med.dosage : '';
      _instructionsController.text = med.instructions;
      _format = med.format;
      _unit = med.hasExplicitDose ? med.unit : defaultUnitForFormat(med.format);
      _mealAnchor = MealAnchor.fromId(med.mealAnchor);
      if (_mealAnchor != null) {
        _selectedAnchors = {_mealAnchor!};
        _customTimes = [];
      } else {
        _selectedAnchors = {};
        _customTimes = [med.scheduledTime];
      }
      _scheduledTime = med.scheduledTime;
      _foodTiming = med.foodTiming;
      _frequency = med.frequency;
      final parsedDays = MedicineFormScheduleSection.parseCustomWeekdays(med.frequency);
      if (parsedDays.isNotEmpty) {
        _isCustomDaysMode = true;
        _customWeekdays = parsedDays;
        _frequency = MedicineFormScheduleSection.formatCustomWeekdays(parsedDays);
      }
      _currentStock = med.currentStock;
      _refillThreshold = med.refillThreshold.clamp(1, math.max(med.totalQuantity, 1));
      _isCritical = med.isCritical;
    } else {
      _scheduledTime = MealAnchor.afterBreakfast.resolveTime(_settings);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    _instructionsController.dispose();
    _scrollController.dispose();
    _nameFocusNode.dispose();
    _dosageFocusNode.dispose();
    super.dispose();
  }

  bool _isValidPositiveNumber(String raw) {
    final parsed = double.tryParse(raw.trim());
    return parsed != null && parsed.isFinite && parsed > 0;
  }

  List<Medicine> _buildMedicinesToSave({
    required String name,
    required String dosageText,
    required String unitText,
    required int effectiveQty,
    required int effectiveThreshold,
    required String effectiveFrequency,
    required int effectiveRefill,
  }) {
    final existing = widget.initialMedicine;
    if (existing != null) {
      return [
        existing.copyWith(
          name: name,
          dosage: dosageText,
          unit: unitText,
          format: _format,
          scheduledTime: _scheduledTime,
          foodTiming: _foodTiming,
          frequency: effectiveFrequency,
          currentStock: _currentStock,
          totalQuantity: effectiveQty,
          refillThreshold: effectiveThreshold,
          isCritical: _isCritical,
          instructions: _instructionsController.text.trim(),
          mealAnchor: _mealAnchor?.id,
          clearMealAnchor: _mealAnchor == null,
        ),
      ];
    }

    final now = DateTime.now();
    final instructions = _instructionsController.text.trim();
    if (_isAsNeeded) {
      return [
        Medicine(
          id: const Uuid().v4(),
          name: name,
          dosage: dosageText,
          unit: unitText,
          format: _format,
          scheduledTime: _scheduledTime,
          foodTiming: 'anytime',
          frequency: Medicine.freqAsNeeded,
          currentStock: _currentStock,
          refillThreshold: effectiveThreshold,
          totalQuantity: effectiveQty,
          lastRefillSize: effectiveRefill,
          mealAnchor: null,
          isCritical: _isCritical,
          instructions: instructions,
          createdAt: now,
        ),
      ];
    }

    final scheduled = <Medicine>[
      for (final anchor in MealAnchor.values.where(_selectedAnchors.contains))
        Medicine(
          id: const Uuid().v4(),
          name: name,
          dosage: dosageText,
          unit: unitText,
          format: _format,
          scheduledTime: anchor.resolveTime(_settings),
          foodTiming: anchor.defaultFoodTiming,
          frequency: effectiveFrequency,
          currentStock: _currentStock,
          refillThreshold: effectiveThreshold,
          totalQuantity: effectiveQty,
          lastRefillSize: effectiveRefill,
          mealAnchor: anchor.id,
          isCritical: _isCritical,
          instructions: instructions,
          createdAt: now,
        ),
      for (final time in _customTimes)
        Medicine(
          id: const Uuid().v4(),
          name: name,
          dosage: dosageText,
          unit: unitText,
          format: _format,
          scheduledTime: time,
          foodTiming: 'anytime',
          frequency: effectiveFrequency,
          currentStock: _currentStock,
          refillThreshold: effectiveThreshold,
          totalQuantity: effectiveQty,
          lastRefillSize: effectiveRefill,
          mealAnchor: null,
          isCritical: _isCritical,
          instructions: instructions,
          createdAt: now,
        ),
    ];

    if (scheduled.isEmpty) {
      scheduled.add(
        Medicine(
          id: const Uuid().v4(),
          name: name,
          dosage: dosageText,
          unit: unitText,
          format: _format,
          scheduledTime: _scheduledTime,
          foodTiming: _foodTiming,
          frequency: effectiveFrequency,
          currentStock: _currentStock,
          refillThreshold: effectiveThreshold,
          totalQuantity: effectiveQty,
          lastRefillSize: effectiveRefill,
          mealAnchor: null,
          isCritical: _isCritical,
          instructions: instructions,
          createdAt: now,
        ),
      );
    }

    scheduled.sort((a, b) => a.scheduledTime.compareTo(b.scheduledTime));
    return scheduled;
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      unawaited(VibrationScope.maybeOf(context)?.alert());
      setState(() => _nameError = 'enter a medicine name');
      _nameFocusNode.requestFocus();
      return;
    }

    final rawDosage = _dosageController.text.trim();
    if (rawDosage.isNotEmpty && !_isValidPositiveNumber(rawDosage)) {
      unawaited(VibrationScope.maybeOf(context)?.alert());
      setState(() {
        _showMoreOptions = true;
        _dosageError = 'enter a valid number';
      });
      _dosageFocusNode.requestFocus();
      return;
    }

    final existing = widget.initialMedicine;
    final effectiveQty = math.max(_currentStock, existing?.totalQuantity ?? 1);
    final effectiveThreshold =
        _refillThreshold.clamp(1, math.max(effectiveQty, 1)).toInt();
    final effectiveFrequency = _isCustomDaysMode
        ? MedicineFormScheduleSection.formatCustomWeekdays(_customWeekdays)
        : _frequency;
    final effectiveRefill =
        existing != null ? existing.lastRefillSize : math.max(_currentStock, 1).toInt();

    final medsToSave = _buildMedicinesToSave(
      name: name,
      dosageText: rawDosage.isEmpty ? Medicine.defaultOmittedDosage : rawDosage,
      unitText: rawDosage.isEmpty ? Medicine.defaultOmittedUnit : _unit,
      effectiveQty: effectiveQty,
      effectiveThreshold: effectiveThreshold,
      effectiveFrequency: effectiveFrequency,
      effectiveRefill: effectiveRefill,
    );

    setState(() {
      _isSaving = true;
      _saveError = null;
    });
    try {
      if (widget.onSaveMany != null && medsToSave.length > 1) {
        await widget.onSaveMany!(medsToSave);
      } else {
        for (final med in medsToSave) {
          await widget.onSave(med);
        }
      }
      if (!mounted) return;
      unawaited(VibrationScope.maybeOf(context)?.success());
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      unawaited(VibrationScope.maybeOf(context)?.alert());
      setState(() {
        _saveError = 'could not save medicine: $e';
        _isSaving = false;
      });
    }
  }

  void _toggleMealAnchor(MealAnchor anchor) {
    setState(() {
      if (_isEditing) {
        _mealAnchor = anchor;
        _selectedAnchors = {anchor};
        _customTimes = [];
        _scheduledTime = anchor.resolveTime(_settings);
        _foodTiming = anchor.defaultFoodTiming;
        return;
      }
      final next = Set<MealAnchor>.of(_selectedAnchors);
      if (next.contains(anchor)) {
        if (next.length + _customTimes.length > 1) {
          next.remove(anchor);
        }
      } else {
        next.add(anchor);
      }
      _selectedAnchors = next;
      if (next.isNotEmpty) {
        final primary = MealAnchor.values.firstWhere(next.contains);
        _mealAnchor = primary;
        _scheduledTime = primary.resolveTime(_settings);
        _foodTiming = primary.defaultFoodTiming;
      }
    });
  }

  Future<void> _addCustomTime() async {
    await showThemedTimePicker(
      context,
      currentHhMm: _scheduledTime,
      onSelected: (picked) => setState(() {
        if (_isEditing) {
          _mealAnchor = null;
          _selectedAnchors = {};
          _customTimes = [picked];
          _scheduledTime = picked;
          _foodTiming = 'anytime';
          return;
        }
        _customTimes = <String>{..._customTimes, picked}.toList()..sort();
        _scheduledTime = picked;
      }),
    );
  }

  void _toggleMoreOptions() {
    final next = !_showMoreOptions;
    setState(() => _showMoreOptions = next);
    if (next) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final cardContext = _moreOptionsKey.currentContext;
        if (cardContext == null) return;
        Scrollable.ensureVisible(
          cardContext,
          alignment: 0.05,
          duration: AppMotion.durationOf(context, AppMotion.medium),
          curve: AppMotion.curve,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final allowedUnits = allowedUnitsForFormat(_format);
    final stockUnit = stockUnitLabelForFormat(_format, count: _currentStock);

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.textTertiary.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        _isEditing ? 'edit medicine' : 'add medicine',
                        style: AppTypography.headlineSmall.copyWith(
                          fontSize: 17,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'close',
                    constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded, size: 19, color: colors.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameController,
                focusNode: _nameFocusNode,
                textInputAction: TextInputAction.next,
                onChanged: (v) {
                  if (_nameError != null && v.trim().isNotEmpty) {
                    setState(() => _nameError = null);
                  }
                },
                style: AppTypography.bodyMedium.copyWith(color: colors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'medicine name (e.g. vitamin d3)',
                  errorText: _nameError,
                  prefixIcon: Icon(
                    Icons.medication_outlined,
                    size: 18,
                    color: colors.sage,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 4,
                runSpacing: 0,
                children: Medicine.formats.map((fmt) {
                  return CompactChip(
                    label: fmt,
                    icon: iconForMedicineFormat(fmt),
                    isSelected: _format == fmt,
                    selectedColor: colors.sage,
                    onTap: () {
                      setState(() {
                        _format = fmt;
                        final nextUnits = allowedUnitsForFormat(fmt);
                        if (!nextUnits.contains(_unit)) {
                          _unit = defaultUnitForFormat(fmt);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              MedicineScheduleCard(
                isEditing: _isEditing,
                isAsNeeded: _isAsNeeded,
                selectedScheduleCount: _selectedScheduleCount,
                selectedAnchor: _mealAnchor,
                selectedAnchors: _selectedAnchors,
                customTimes: _customTimes,
                onToggleMealAnchor: _toggleMealAnchor,
                onAddCustomTime: _addCustomTime,
                onRemoveCustomTime: (time) => setState(() {
                  if (_isEditing) return;
                  if (_selectedAnchors.isEmpty && _customTimes.length <= 1) return;
                  _customTimes = _customTimes.where((t) => t != time).toList();
                }),
              ),
              const SizedBox(height: 14),
              MedicineMoreOptionsCard(
                key: _moreOptionsKey,
                expanded: _showMoreOptions,
                onToggleExpanded: _toggleMoreOptions,
                dosageController: _dosageController,
                dosageFocusNode: _dosageFocusNode,
                dosageError: _dosageError,
                onDosageChanged: (v) {
                  if (_dosageError != null &&
                      (v.trim().isEmpty || _isValidPositiveNumber(v))) {
                    setState(() => _dosageError = null);
                  }
                },
                allowedUnits: allowedUnits,
                selectedUnit: _unit,
                onUnitChanged: (u) => setState(() => _unit = u),
                isCustomDaysMode: _isCustomDaysMode,
                frequency: _frequency,
                isAsNeeded: _isAsNeeded,
                customWeekdays: _customWeekdays,
                onSelectDayPreset: (value) => setState(() {
                  _isCustomDaysMode = false;
                  _frequency = value;
                }),
                onSelectCustomDays: () => setState(() {
                  _isCustomDaysMode = true;
                  _frequency = MedicineFormScheduleSection.formatCustomWeekdays(
                    _customWeekdays,
                  );
                }),
                onToggleWeekday: (weekday) => setState(() {
                  final next = Set<int>.of(_customWeekdays);
                  if (next.contains(weekday)) {
                    if (next.length > 1) next.remove(weekday);
                  } else {
                    next.add(weekday);
                  }
                  _customWeekdays = next;
                  _frequency = MedicineFormScheduleSection.formatCustomWeekdays(next);
                }),
                onAsNeededChanged: (v) => setState(() {
                  _isCustomDaysMode = false;
                  _frequency = v ? Medicine.freqAsNeeded : Medicine.freqDaily;
                }),
                stockUnit: stockUnit,
                currentStock: _currentStock,
                onDecrementStock: () => setState(() {
                  if (_currentStock > 0) _currentStock--;
                }),
                onIncrementStock: () => setState(() => _currentStock++),
                refillThreshold: _refillThreshold,
                onDecrementRefill: () => setState(() {
                  if (_refillThreshold > 1) _refillThreshold--;
                }),
                onIncrementRefill: () => setState(() => _refillThreshold++),
                isCritical: _isCritical,
                onCriticalChanged: (v) => setState(() => _isCritical = v),
                instructionsController: _instructionsController,
              ),
              if (_saveError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _saveError!,
                  style: AppTypography.bodySmall.copyWith(color: colors.alertRed),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.sage,
                    foregroundColor: colors.onPrimary,
                  ),
                  onPressed: _isSaving ? null : _submit,
                  child: _isSaving
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(colors.onPrimary),
                          ),
                        )
                      : Text(
                          _isEditing
                              ? 'save changes'
                              : (_selectedScheduleCount > 1
                                  ? 'save $_selectedScheduleCount schedules'
                                  : 'save medicine'),
                          style: AppTypography.sans(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: colors.onPrimary,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
