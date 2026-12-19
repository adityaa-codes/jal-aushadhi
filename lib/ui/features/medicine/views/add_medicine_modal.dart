import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';
import '../../../../domain/models/medicine.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/vibration_scope.dart';
import 'widgets/medicine_form_identity_section.dart';
import 'widgets/medicine_form_inventory_section.dart';
import 'widgets/medicine_form_schedule_section.dart';

/// Backwards-compatible alias preserved for tests and callers referencing AddMedicineModal.
typedef AddMedicineModal = MedicineFormModal;

/// Modal bottom sheet for creating a new prescription or editing an existing medicine.
class MedicineFormModal extends StatefulWidget {
  final Medicine? initialMedicine;
  final FutureOr<void> Function(Medicine) onSave;

  const MedicineFormModal({
    super.key,
    this.initialMedicine,
    required this.onSave,
  });

  static Future<void> show(
    BuildContext context, {
    Medicine? initialMedicine,
    required FutureOr<void> Function(Medicine) onSave,
  }) {
    final colors = AppColors.of(context);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.border, width: 1.2),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => MedicineFormModal(
        initialMedicine: initialMedicine,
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
  final _instructionsFocusNode = FocusNode();
  final _scrollController = ScrollController();

  String? _nameError;
  String? _dosageError;
  String? _saveError;
  bool _isSaving = false;

  String _format = 'pill';
  String _unit = 'mg';
  String _scheduledTime = '08:30';
  String _foodTiming = 'after food';
  String _frequency = 'daily';
  bool _isCustomDaysMode = false;
  Set<int> _customWeekdays = {DateTime.monday, DateTime.wednesday, DateTime.friday};
  int _currentStock = 30;
  int _totalQuantity = 30;
  int _refillThreshold = 7;
  bool _isCritical = false;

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
      _totalQuantity = math.max(med.totalQuantity, med.currentStock);
      _refillThreshold = _totalQuantity > 0
          ? med.refillThreshold.clamp(1, _totalQuantity)
          : 1;
      _isCritical = med.isCritical;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    _instructionsController.dispose();
    _nameFocusNode.dispose();
    _dosageFocusNode.dispose();
    _instructionsFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _stockUnitLabel() {
    return switch (_format) {
      'capsule' => 'caps',
      'drops' => 'drops',
      'syrup' => 'ml',
      _ => 'pills',
    };
  }

  bool _isValidPositiveNumber(String raw) {
    final parsed = double.tryParse(raw.trim());
    return parsed != null && parsed.isFinite && parsed > 0;
  }

  void _clampThresholdToCapacity() {
    final maxAllowed = math.max(_totalQuantity, 1);
    if (_refillThreshold > maxAllowed) {
      _refillThreshold = maxAllowed;
    }
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      unawaited(VibrationScope.maybeOf(context)?.alert());
      setState(() {
        _nameError = 'Medicine name is required';
      });
      _nameFocusNode.requestFocus();
      if (_scrollController.hasClients) {
        if (MediaQuery.disableAnimationsOf(context)) {
          _scrollController.jumpTo(0);
        } else {
          await _scrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          );
        }
      }
      return;
    }

    final dosageText = _dosageController.text.trim();
    if (!_isValidPositiveNumber(dosageText)) {
      unawaited(VibrationScope.maybeOf(context)?.alert());
      setState(() {
        _dosageError = 'Enter positive number';
      });
      _dosageFocusNode.requestFocus();
      return;
    }

    final existing = widget.initialMedicine;
    final totalQty = _isEditing
        ? math.max(_totalQuantity, _currentStock)
        : math.max(_currentStock, 1);
    final effectiveThreshold =
        _refillThreshold.clamp(1, math.max(totalQty, 1)).toInt();
    final effectiveFrequency = _isCustomDaysMode
        ? MedicineFormScheduleSection.formatCustomWeekdays(_customWeekdays)
        : _frequency;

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
            totalQuantity: totalQty,
            refillThreshold: effectiveThreshold,
            isCritical: _isCritical,
            instructions: _instructionsController.text.trim(),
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
            totalQuantity: totalQty,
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
        _saveError = 'failed to save prescription: $e';
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4.5,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              _buildModalHeader(colors),
              const SizedBox(height: 16),
              MedicineFormIdentitySection(
                nameController: _nameController,
                dosageController: _dosageController,
                nameFocusNode: _nameFocusNode,
                dosageFocusNode: _dosageFocusNode,
                nextFocusNode: _instructionsFocusNode,
                nameError: _nameError,
                dosageError: _dosageError,
                format: _format,
                unit: _unit,
                onNameChanged: (val) {
                  if (_nameError != null && val.trim().isNotEmpty) {
                    setState(() => _nameError = null);
                  }
                },
                onDosageChanged: (val) {
                  if (_dosageError != null && _isValidPositiveNumber(val)) {
                    setState(() => _dosageError = null);
                  }
                },
                onFormatChanged: (f) => setState(() => _format = f),
                onUnitChanged: (u) => setState(() => _unit = u),
              ),
              const SizedBox(height: 14),
              MedicineFormScheduleSection(
                scheduledTime: _scheduledTime,
                frequency: _frequency,
                customWeekdays: _customWeekdays,
                isCustomDaysMode: _isCustomDaysMode,
                foodTiming: _foodTiming,
                instructionsController: _instructionsController,
                instructionsFocusNode: _instructionsFocusNode,
                onScheduledTimeChanged: (v) => setState(() => _scheduledTime = v),
                onFrequencyPresetSelected: (freq) => setState(() {
                  _isCustomDaysMode = false;
                  _frequency = freq;
                }),
                onCustomDaysSelected: () => setState(() {
                  _isCustomDaysMode = true;
                  if (_customWeekdays.isEmpty) {
                    _customWeekdays = {DateTime.monday};
                  }
                  _frequency = MedicineFormScheduleSection.formatCustomWeekdays(
                    _customWeekdays,
                  );
                }),
                onToggleCustomWeekday: (day) => setState(() {
                  final next = Set<int>.of(_customWeekdays);
                  if (next.contains(day)) {
                    if (next.length > 1) next.remove(day);
                  } else {
                    next.add(day);
                  }
                  _customWeekdays = next;
                  _frequency = MedicineFormScheduleSection.formatCustomWeekdays(
                    next,
                  );
                }),
                onFoodTimingChanged: (t) => setState(() => _foodTiming = t),
                onSubmitted: _submit,
              ),
              const SizedBox(height: 14),
              MedicineFormInventorySection(
                isEditing: _isEditing,
                stockUnit: _stockUnitLabel(),
                currentStock: _currentStock,
                refillThreshold: _refillThreshold,
                totalQuantity: _totalQuantity,
                isCritical: _isCritical,
                onDecrementStock: () => setState(() {
                  if (_currentStock > 0) {
                    _currentStock--;
                    if (!_isEditing && _currentStock > 0) {
                      _totalQuantity = _currentStock;
                    }
                    _clampThresholdToCapacity();
                  }
                }),
                onIncrementStock: () => setState(() {
                  _currentStock++;
                  if (_currentStock > _totalQuantity || !_isEditing) {
                    _totalQuantity = _currentStock;
                  }
                }),
                onDecrementThreshold: () => setState(() {
                  if (_refillThreshold > 1) _refillThreshold--;
                }),
                onIncrementThreshold: () => setState(() {
                  if (_refillThreshold < math.max(_totalQuantity, 1)) {
                    _refillThreshold++;
                  }
                }),
                onDecrementTotal: () => setState(() {
                  if (_totalQuantity > _currentStock && _totalQuantity > 1) {
                    _totalQuantity--;
                    _clampThresholdToCapacity();
                  }
                }),
                onIncrementTotal: () => setState(() => _totalQuantity++),
                onCriticalChanged: (val) => setState(() => _isCritical = val),
              ),
                if (_saveError != null) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.alertRedMuted,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: colors.alertRed.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Text(
                        _saveError!,
                        style: AppTypography.mono(
                          fontSize: 12,
                          color: colors.alertRed,
                        ),
                      ),
                    ),
                  ),
                ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.sage,
                    foregroundColor: colors.onPrimary,
                    elevation: 0,
                    minimumSize: const Size(double.infinity, 48),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _isSaving ? null : _submit,
                  child: _isSaving
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            semanticsLabel: 'Saving prescription',
                            valueColor: AlwaysStoppedAnimation<Color>(
                              colors.onPrimary,
                            ),
                          ),
                        )
                      : Text(
                          _isEditing ? 'update prescription' : 'save to locker',
                          style: AppTypography.mono(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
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

  Widget _buildModalHeader(AppColorTokens colors) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: colors.sageMuted.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: colors.sage.withValues(alpha: 0.3)),
          ),
          child: Icon(Icons.medication_outlined, size: 18, color: colors.sage),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  _isEditing ? 'edit medicine' : 'add medicine',
                  style: AppTypography.headlineSmall.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              Text(
                'offline · local database',
                style: AppTypography.mono(
                  fontSize: 11,
                  color: colors.textTertiary,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Close',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          icon: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: colors.surfaceElevated,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.border),
            ),
            child: Icon(Icons.close, size: 16, color: colors.textSecondary),
          ),
        ),
      ],
    );
  }
}
