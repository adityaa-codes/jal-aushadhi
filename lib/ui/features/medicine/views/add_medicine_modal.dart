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
import '../../../core/widgets/compact_switch.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../../../core/widgets/medicine_format_icon.dart';
import '../../../core/widgets/themed_time_picker.dart';
import '../../../core/widgets/vibration_scope.dart';
import 'widgets/medicine_form_schedule_section.dart';

/// Backwards-compatible alias preserved for tests and callers referencing AddMedicineModal.
typedef AddMedicineModal = MedicineFormModal;

/// Calm 1-screen v2 add/edit medicine sheet with meal-anchor auto-fill and collapsed more options.
class MedicineFormModal extends StatefulWidget {
  final Medicine? initialMedicine;
  final UserSettings? userSettings;
  final FutureOr<void> Function(Medicine) onSave;

  const MedicineFormModal({
    super.key,
    this.initialMedicine,
    this.userSettings,
    required this.onSave,
  });

  static Future<void> show(
    BuildContext context, {
    Medicine? initialMedicine,
    UserSettings? userSettings,
    required FutureOr<void> Function(Medicine) onSave,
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
      ),
    );
  }

  @override
  State<MedicineFormModal> createState() => _MedicineFormModalState();
}

class _MedicineFormModalState extends State<MedicineFormModal> {
  final _nameController = TextEditingController();
  final _dosageController = TextEditingController(text: '500');
  final _instructionsController = TextEditingController();
  final _nameFocusNode = FocusNode();
  final _dosageFocusNode = FocusNode();

  String? _nameError;
  String? _dosageError;
  String? _saveError;
  bool _isSaving = false;
  bool _showMoreOptions = false;

  String _format = 'pill';
  String _unit = 'mg';
  MealAnchor? _mealAnchor = MealAnchor.afterBreakfast;
  String _scheduledTime = '08:30';
  String _foodTiming = 'after food';
  String _frequency = 'daily';
  bool _isCustomDaysMode = false;
  Set<int> _customWeekdays = {DateTime.monday, DateTime.wednesday, DateTime.friday};
  int _currentStock = 30;
  int _refillThreshold = 7;
  bool _isCritical = false;

  UserSettings get _settings => widget.userSettings ?? const UserSettings();
  bool get _isEditing => widget.initialMedicine != null;

  @override
  void initState() {
    super.initState();
    final med = widget.initialMedicine;
    if (med != null) {
      _nameController.text = med.name;
      _dosageController.text = med.dosage;
      _instructionsController.text = med.instructions;
      _format = med.format;
      _unit = med.unit;
      _mealAnchor = MealAnchor.fromId(med.mealAnchor);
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
    _nameFocusNode.dispose();
    _dosageFocusNode.dispose();
    super.dispose();
  }

  bool _isValidPositiveNumber(String raw) {
    final parsed = double.tryParse(raw.trim());
    return parsed != null && parsed.isFinite && parsed > 0;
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

    final dosageText = _dosageController.text.trim();
    if (!_isValidPositiveNumber(dosageText)) {
      unawaited(VibrationScope.maybeOf(context)?.alert());
      setState(() => _dosageError = 'enter a valid number');
      _dosageFocusNode.requestFocus();
      return;
    }

    final existing = widget.initialMedicine;
    final effectiveQty = math.max(_currentStock, existing?.totalQuantity ?? 1);
    final effectiveThreshold = _refillThreshold.clamp(1, math.max(effectiveQty, 1)).toInt();
    final effectiveFrequency = _isCustomDaysMode
        ? MedicineFormScheduleSection.formatCustomWeekdays(_customWeekdays)
        : _frequency;
    final int effectiveRefill = existing != null
        ? existing.lastRefillSize
        : math.max(_currentStock, 1).toInt();

    final med = existing != null
        ? existing.copyWith(
            name: name,
            dosage: dosageText,
            unit: _unit,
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
          )
        : Medicine(
            id: const Uuid().v4(),
            name: name,
            dosage: dosageText,
            unit: _unit,
            format: _format,
            scheduledTime: _scheduledTime,
            foodTiming: _foodTiming,
            frequency: effectiveFrequency,
            currentStock: _currentStock,
            refillThreshold: effectiveThreshold,
            totalQuantity: effectiveQty,
            lastRefillSize: effectiveRefill,
            mealAnchor: _mealAnchor?.id,
            isCritical: _isCritical,
            instructions: _instructionsController.text.trim(),
            createdAt: DateTime.now(),
          );

    setState(() {
      _isSaving = true;
      _saveError = null;
    });
    try {
      await widget.onSave(med);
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
              // Medicine name.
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
              // Format icon chips.
              Wrap(
                spacing: 4,
                runSpacing: 0,
                children: const ['pill', 'capsule', 'drops', 'syrup'].map((fmt) {
                  return fmt;
                }).map((fmt) {
                  final selected = _format == fmt;
                  return CompactChip(
                    label: fmt,
                    icon: iconForMedicineFormat(fmt),
                    isSelected: selected,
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
              const SizedBox(height: 12),
              // Dose + format-filtered unit chips.
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 96,
                    child: TextField(
                      controller: _dosageController,
                      focusNode: _dosageFocusNode,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (v) {
                        if (_dosageError != null && _isValidPositiveNumber(v)) {
                          setState(() => _dosageError = null);
                        }
                      },
                      style: AppTypography.mono(
                        fontSize: 13.5,
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        hintText: 'dose',
                        errorText: _dosageError,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 0,
                      children: allowedUnits
                          .map(
                            (u) => CompactChip(
                              label: u,
                              isSelected: _unit == u,
                              selectedColor: colors.slateBlue,
                              onTap: () => setState(() => _unit = u),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Meal anchors with auto-filled time.
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Text(
                      'when',
                      style: AppTypography.sans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textSecondary,
                      ),
                    ),
                    FocusableSurface(
                      semanticLabel: 'custom time $_scheduledTime',
                      minHeight: 28,
                      borderRadius: BorderRadius.circular(999),
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      onTap: () async {
                        await showThemedTimePicker(
                          context,
                          currentHhMm: _scheduledTime,
                          onSelected: (picked) => setState(() {
                            _mealAnchor = null;
                            _scheduledTime = picked;
                          }),
                        );
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.schedule_rounded, size: 13, color: colors.slateBlue),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              _mealAnchor == null ? _scheduledTime : 'custom ($_scheduledTime)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.mono(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: colors.slateBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 4,
                runSpacing: 0,
                children: MealAnchor.values.map((anchor) {
                  final icon = switch (anchor) {
                    MealAnchor.beforeBreakfast => Icons.wb_twilight_rounded,
                    MealAnchor.afterBreakfast => Icons.free_breakfast_rounded,
                    MealAnchor.withLunch => Icons.wb_sunny_rounded,
                    MealAnchor.afterDinner => Icons.restaurant_rounded,
                    MealAnchor.bedtime => Icons.nights_stay_rounded,
                  };
                  return CompactChip(
                    label: anchor.label,
                    icon: icon,
                    isSelected: _mealAnchor == anchor,
                    selectedColor: colors.alertAmber,
                    onTap: () => setState(() {
                      _mealAnchor = anchor;
                      _scheduledTime = anchor.resolveTime(_settings);
                      _foodTiming = anchor.defaultFoodTiming;
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              // Collapsed `+ more options` with 4 icon glyphs.
              FocusableSurface(
                semanticLabel: _showMoreOptions ? 'hide more options' : 'show more options',
                shrinkWrap: false,
                haptic: SurfaceHaptic.selection,
                borderRadius: BorderRadius.circular(12),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                onTap: () => setState(() => _showMoreOptions = !_showMoreOptions),
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        _showMoreOptions ? 'less options' : '+ more options',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.sans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (MediaQuery.textScalerOf(context).scale(1.0) <= 1.35) ...[
                      Icon(Icons.inventory_2_outlined, size: 13, color: colors.textTertiary),
                      const SizedBox(width: 5),
                      Icon(Icons.calendar_view_week_rounded, size: 13, color: colors.textTertiary),
                      const SizedBox(width: 5),
                      Icon(Icons.notes_rounded, size: 13, color: colors.textTertiary),
                      const SizedBox(width: 5),
                      Icon(Icons.notifications_active_outlined, size: 13, color: colors.textTertiary),
                    ],
                    const Spacer(),
                    AnimatedRotation(
                      turns: _showMoreOptions ? 0.5 : 0.0,
                      duration: AppMotion.durationOf(context, AppMotion.fast),
                      curve: AppMotion.curve,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedSize(
                duration: AppMotion.durationOf(context, AppMotion.medium),
                curve: AppMotion.curve,
                alignment: Alignment.topCenter,
                child: !_showMoreOptions
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.surfaceElevated.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _InlineStepperRow(
                                label: 'in stock ($stockUnit)',
                                value: _currentStock,
                                onDecrement: () => setState(() {
                                  if (_currentStock > 0) _currentStock--;
                                }),
                                onIncrement: () => setState(() => _currentStock++),
                              ),
                              const SizedBox(height: 8),
                              _InlineStepperRow(
                                label: 'refill warning at',
                                value: _refillThreshold,
                                onDecrement: () => setState(() {
                                  if (_refillThreshold > 1) _refillThreshold--;
                                }),
                                onIncrement: () => setState(() => _refillThreshold++),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 4,
                                runSpacing: 0,
                                children: [
                                  ...MedicineFormScheduleSection.frequencyPresets.map(
                                    (preset) => CompactChip(
                                      label: preset,
                                      isSelected:
                                          !_isCustomDaysMode && _frequency == preset,
                                      selectedColor: colors.sage,
                                      onTap: () => setState(() {
                                        _isCustomDaysMode = false;
                                        _frequency = preset;
                                      }),
                                    ),
                                  ),
                                  CompactChip(
                                    label: 'custom days',
                                    isSelected: _isCustomDaysMode,
                                    selectedColor: colors.sage,
                                    onTap: () => setState(() {
                                      _isCustomDaysMode = true;
                                      _frequency = MedicineFormScheduleSection
                                          .formatCustomWeekdays(_customWeekdays);
                                    }),
                                  ),
                                ],
                              ),
                              AnimatedSize(
                                duration:
                                    AppMotion.durationOf(context, AppMotion.fast),
                                curve: AppMotion.curve,
                                alignment: Alignment.topCenter,
                                child: !_isCustomDaysMode
                                    ? const SizedBox.shrink()
                                    : Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: Wrap(
                                          spacing: 4,
                                          runSpacing: 0,
                                          children: MedicineFormScheduleSection
                                              .weekdayChoices
                                              .map((c) {
                                            final selected =
                                                _customWeekdays.contains(c.weekday);
                                            return CompactChip(
                                              label: c.label,
                                              isSelected: selected,
                                              selectedColor: colors.slateBlue,
                                              onTap: () => setState(() {
                                                final next =
                                                    Set<int>.of(_customWeekdays);
                                                if (next.contains(c.weekday)) {
                                                  if (next.length > 1) {
                                                    next.remove(c.weekday);
                                                  }
                                                } else {
                                                  next.add(c.weekday);
                                                }
                                                _customWeekdays = next;
                                                _frequency =
                                                    MedicineFormScheduleSection
                                                        .formatCustomWeekdays(next);
                                              }),
                                            );
                                          }).toList(),
                                        ),
                                      ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _instructionsController,
                                style: AppTypography.bodySmall
                                    .copyWith(color: colors.textPrimary),
                                decoration: const InputDecoration(
                                  hintText: 'short note (optional)',
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'urgent reminder',
                                      style: AppTypography.bodySmall.copyWith(
                                        color: colors.textPrimary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  CompactSwitch(
                                    semanticLabel: 'urgent reminder toggle',
                                    value: _isCritical,
                                    activeTrackColor: colors.alertRed,
                                    onChanged: (v) => setState(() => _isCritical = v),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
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
                    elevation: 0,
                    minimumSize: const Size(double.infinity, 42),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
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
                          _isEditing ? 'save changes' : 'save medicine',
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

class _InlineStepperRow extends StatelessWidget {
  final String label;
  final int value;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  const _InlineStepperRow({
    required this.label,
    required this.value,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTypography.bodySmall.copyWith(color: colors.textPrimary),
          ),
        ),
        IconButton(
          tooltip: 'decrease $label',
          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
          padding: EdgeInsets.zero,
          onPressed: onDecrement,
          icon: Icon(Icons.remove_circle_outline_rounded, size: 19, color: colors.textSecondary),
        ),
        SizedBox(
          width: 36,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: AppTypography.mono(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
        ),
        IconButton(
          tooltip: 'increase $label',
          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
          padding: EdgeInsets.zero,
          onPressed: onIncrement,
          icon: Icon(Icons.add_circle_outline_rounded, size: 19, color: colors.sage),
        ),
      ],
    );
  }
}
