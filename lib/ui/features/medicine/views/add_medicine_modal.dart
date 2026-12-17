import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../../../data/services/vibration_service.dart';
import '../../../../domain/models/medicine.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/compact_chip.dart';
import '../../../core/widgets/compact_switch.dart';
import '../../../core/widgets/stepper_control.dart';
import '../../../core/widgets/themed_time_picker.dart';

/// Backwards-compatible alias preserved for tests and callers referencing AddMedicineModal.
typedef AddMedicineModal = MedicineFormModal;

/// Modal bottom sheet for creating a new prescription or editing an existing medicine.
class MedicineFormModal extends StatefulWidget {
  final Medicine? initialMedicine;
  final void Function(Medicine) onSave;

  const MedicineFormModal({
    super.key,
    this.initialMedicine,
    required this.onSave,
  });

  static Future<void> show(
    BuildContext context, {
    Medicine? initialMedicine,
    required void Function(Medicine) onSave,
  }) {
    final colors = AppColors.of(context);
    return showModalBottomSheet(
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

  String _format = 'pill';
  String _unit = 'mg';
  String _scheduledTime = '08:30';
  String _foodTiming = 'after food';
  String _frequency = 'daily';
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
      _currentStock = med.currentStock;
      _totalQuantity = math.max(med.totalQuantity, med.currentStock);
      _refillThreshold = med.refillThreshold;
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
    switch (_format) {
      case 'capsule':
        return 'caps';
      case 'drops':
        return 'drops';
      case 'syrup':
        return 'ml';
      case 'pill':
      default:
        return 'pills';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final stockUnit = _stockUnitLabel();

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
              Row(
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
                          style: AppTypography.mono(fontSize: 11, color: colors.textTertiary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: () => Navigator.pop(context),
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
              ),
              const SizedBox(height: 16),
              Text(
                'name & format',
                style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _nameController,
                focusNode: _nameFocusNode,
                textInputAction: TextInputAction.next,
                onSubmitted: (_) => _dosageFocusNode.requestFocus(),
                onChanged: (val) {
                  if (_nameError != null && val.trim().isNotEmpty) {
                    setState(() => _nameError = null);
                  }
                },
                style: AppTypography.mono(fontSize: 14, color: colors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'e.g. metformin',
                  errorText: _nameError,
                  errorStyle: AppTypography.mono(fontSize: 11, color: colors.alertRed),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: ['pill', 'capsule', 'drops', 'syrup'].map((f) {
                  return CompactChip(
                    label: f,
                    isSelected: _format == f,
                    selectedColor: colors.sage,
                    onTap: () => setState(() => _format = f),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Text(
                'dosage & strength',
                style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
              ),
              const SizedBox(height: 6),
              LayoutBuilder(
                builder: (context, constraints) {
                  final stackDosage = MediaQuery.textScalerOf(context).scale(1.0) > 1.35 ||
                      constraints.maxWidth < 300;
                  final dosageField = TextField(
                    controller: _dosageController,
                    focusNode: _dosageFocusNode,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => _instructionsFocusNode.requestFocus(),
                    onChanged: (val) {
                      if (_dosageError != null && _isValidPositiveNumber(val)) {
                        setState(() => _dosageError = null);
                      }
                    },
                    style: AppTypography.mono(fontSize: 14, color: colors.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'strength',
                      hintText: '500',
                      errorText: _dosageError,
                      errorStyle: AppTypography.mono(fontSize: 10.5, color: colors.alertRed),
                    ),
                  );
                  final unitChips = Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: ['mg', 'mcg', 'ml', 'iu', 'tabs'].map((u) {
                      return CompactChip(
                        label: u,
                        isSelected: _unit.toLowerCase() == u,
                        selectedColor: colors.sage,
                        onTap: () => setState(() => _unit = u),
                      );
                    }).toList(),
                  );
                  if (stackDosage) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [dosageField, const SizedBox(height: 8), unitChips],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 110, child: dosageField),
                      const SizedBox(width: 8),
                      Expanded(child: unitChips),
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),
              Text(
                'schedule & meal timing',
                style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'Scheduled dose time $_scheduledTime. Tap to change',
                    excludeSemantics: true,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => showThemedTimePicker(
                          context,
                          currentHhMm: _scheduledTime,
                          onSelected: (val) => setState(() => _scheduledTime = val),
                        ),
                        borderRadius: BorderRadius.circular(6),
                        focusColor: colors.borderFocused.withValues(alpha: 0.25),
                        child: Ink(
                          decoration: BoxDecoration(
                            color: colors.surfaceElevated,
                            border: Border.all(color: colors.border),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            alignment: Alignment.center,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.schedule, size: 14, color: colors.textSecondary),
                                const SizedBox(width: 6),
                                Text(
                                  _scheduledTime,
                                  style: AppTypography.mono(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: colors.sage,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: ['daily', 'weekdays', 'as needed'].map((freq) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: CompactChip(
                              label: freq,
                              isSelected: _frequency == freq,
                              selectedColor: colors.sage,
                              onTap: () => setState(() => _frequency = freq),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: ['before food', 'with meal', 'after food', 'anytime'].map((food) {
                  return CompactChip(
                    label: food,
                    isSelected: _foodTiming == food,
                    selectedColor: colors.sage,
                    onTap: () => setState(() => _foodTiming = food),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Text(
                'instructions / notes (optional)',
                style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _instructionsController,
                focusNode: _instructionsFocusNode,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                style: AppTypography.mono(fontSize: 13, color: colors.textPrimary),
                decoration: const InputDecoration(
                  hintText: 'e.g. take with water, avoid dairy',
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'refill alert & inventory',
                style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
              ),
              const SizedBox(height: 6),
              LayoutBuilder(
                builder: (context, constraints) {
                  final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                  final stockCol = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'current stock',
                        style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
                      ),
                      const SizedBox(height: 4),
                      StepperControl(
                        itemLabel: 'current stock',
                        valueText: '$_currentStock $stockUnit',
                        onDecrement: () {
                          if (_currentStock > 0) {
                            setState(() {
                              _currentStock--;
                              if (!_isEditing && _currentStock > 0) {
                                _totalQuantity = _currentStock;
                              }
                            });
                          }
                        },
                        onIncrement: () {
                          setState(() {
                            _currentStock++;
                            if (_currentStock > _totalQuantity || !_isEditing) {
                              _totalQuantity = _currentStock;
                            }
                          });
                        },
                        accentColor: colors.textPrimary,
                      ),
                    ],
                  );
                  final thresholdCol = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'alert when below',
                        style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
                      ),
                      const SizedBox(height: 4),
                      StepperControl(
                        itemLabel: 'refill threshold',
                        valueText: '$_refillThreshold $stockUnit',
                        onDecrement: () {
                          if (_refillThreshold > 1) {
                            setState(() => _refillThreshold--);
                          }
                        },
                        onIncrement: () => setState(() => _refillThreshold++),
                        accentColor: colors.alertAmber,
                      ),
                    ],
                  );
                  if (constraints.maxWidth < 400 || textScale > 1.25) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        stockCol,
                        const SizedBox(height: 10),
                        thresholdCol,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: stockCol),
                      const SizedBox(width: 12),
                      Expanded(child: thresholdCol),
                    ],
                  );
                },
              ),
              if (_isEditing) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Text(
                        'total pack capacity',
                        style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
                      ),
                      StepperControl(
                        itemLabel: 'total pack capacity',
                        valueText: '$_totalQuantity $stockUnit',
                        onDecrement: () {
                          if (_totalQuantity > _currentStock && _totalQuantity > 1) {
                            setState(() => _totalQuantity--);
                          }
                        },
                        onIncrement: () => setState(() => _totalQuantity++),
                        accentColor: colors.sage,
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: _isCritical
                        ? colors.alertRed.withValues(alpha: 0.6)
                        : colors.border,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.priority_high,
                      size: 16,
                      color: _isCritical ? colors.alertRed : colors.textTertiary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'life-critical medication',
                            style: AppTypography.mono(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _isCritical ? colors.alertRed : colors.textPrimary,
                            ),
                          ),
                          Text(
                            'triggers loud continuous alarm stream',
                            style: AppTypography.mono(fontSize: 11, color: colors.textTertiary),
                          ),
                        ],
                      ),
                    ),
                    CompactSwitch(
                      semanticLabel: 'life-critical medication',
                      value: _isCritical,
                      activeThumbColor: colors.alertRed,
                      activeTrackColor: colors.alertRedMuted,
                      onChanged: (val) => setState(() => _isCritical = val),
                    ),
                  ],
                ),
              ),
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
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _submit,
                  child: Text(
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

  bool _isValidPositiveNumber(String raw) {
    final parsed = double.tryParse(raw.trim());
    return parsed != null && parsed > 0;
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      VibrationService.instance.alert();
      setState(() {
        _nameError = 'Medicine name is required';
      });
      _nameFocusNode.requestFocus();
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
      return;
    }

    final dosageText = _dosageController.text.trim();
    if (!_isValidPositiveNumber(dosageText)) {
      VibrationService.instance.alert();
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

    final med = existing != null
        ? existing.copyWith(
            name: name,
            dosage: dosageText,
            unit: _unit,
            format: _format,
            scheduledTime: _scheduledTime,
            foodTiming: _foodTiming,
            frequency: _frequency,
            currentStock: _currentStock,
            totalQuantity: totalQty,
            refillThreshold: _refillThreshold,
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
            frequency: _frequency,
            currentStock: _currentStock,
            refillThreshold: _refillThreshold,
            totalQuantity: totalQty,
            isCritical: _isCritical,
            instructions: _instructionsController.text.trim(),
            createdAt: DateTime.now(),
          );

    VibrationService.instance.success();
    widget.onSave(med);
    Navigator.pop(context);
  }
}
