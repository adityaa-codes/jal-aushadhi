import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/compact_chip.dart';
import '../../../core/widgets/compact_switch.dart';
import '../../../core/widgets/stepper_control.dart';
import '../../../../domain/models/medicine.dart';

class AddMedicineModal extends StatefulWidget {
  final Function(Medicine) onSave;

  const AddMedicineModal({super.key, required this.onSave});

  static Future<void> show(BuildContext context, {required Function(Medicine) onSave}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: AppColors.border, width: 1.2),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => AddMedicineModal(onSave: onSave),
    );
  }

  @override
  State<AddMedicineModal> createState() => _AddMedicineModalState();
}

class _AddMedicineModalState extends State<AddMedicineModal> {
  final _nameController = TextEditingController();
  final _dosageController = TextEditingController(text: '500');
  final _instructionsController = TextEditingController();
  final _nameFocusNode = FocusNode();
  final _instructionsFocusNode = FocusNode();
  final _scrollController = ScrollController();
  String? _nameError;

  String _format = 'pill';
  String _unit = 'mg';
  String _scheduledTime = '08:30';
  String _foodTiming = 'after food';
  String _frequency = 'daily';
  int _currentStock = 30;
  int _refillThreshold = 7;
  bool _isCritical = false;

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    _instructionsController.dispose();
    _nameFocusNode.dispose();
    _instructionsFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
              // Grab handle
              Center(
                child: Container(
                  width: 42,
                  height: 4.5,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),

              // Header
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.sageMuted.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.sage.withValues(alpha: 0.3)),
                    ),
                    child: Icon(Icons.medication_outlined, size: 18, color: AppColors.sage),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('add medicine', style: AppTypography.headlineSmall.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
                        Text('offline · local database', style: AppTypography.mono(fontSize: 11, color: AppColors.textTertiary)),
                      ],
                    ),
                  ),
                  Semantics(
                    label: 'Close',
                    button: true,
                    child: Tooltip(
                      message: 'Close',
                      child: InkWell(
                        onTap: () => Navigator.pop(context),
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: AppColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Icon(Icons.close, size: 16, color: AppColors.textSecondary),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 1. Medicine Name & Format
              Text('name & format', style: AppTypography.labelMono),
              const SizedBox(height: 6),
              TextField(
                controller: _nameController,
                focusNode: _nameFocusNode,
                textInputAction: TextInputAction.next,
                onChanged: (val) {
                  if (_nameError != null && val.trim().isNotEmpty) {
                    setState(() => _nameError = null);
                  }
                },
                style: AppTypography.mono(fontSize: 14, color: AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText: 'e.g. metformin',
                  errorText: _nameError,
                  errorStyle: AppTypography.mono(fontSize: 11, color: AppColors.alertRed),
                  isDense: true,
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
                    selectedColor: AppColors.sage,
                    onTap: () => setState(() => _format = f),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              // 2. Dosage & Unit
              Text('dosage & strength', style: AppTypography.labelMono),
              const SizedBox(height: 6),
              Row(
                children: [
                  SizedBox(
                    width: 90,
                    child: TextField(
                      controller: _dosageController,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      style: AppTypography.mono(fontSize: 14, color: AppColors.textPrimary),
                      decoration: const InputDecoration(
                        labelText: 'strength',
                        hintText: '500',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: ['mg', 'ml', 'iu', 'tabs'].map((u) {
                        return CompactChip(
                          label: u,
                          isSelected: _unit == u,
                          selectedColor: AppColors.sage,
                          onTap: () => setState(() => _unit = u),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 3. Timing, Frequency & Food
              Text('schedule & meal timing', style: AppTypography.labelMono),
              const SizedBox(height: 6),
              Row(
                children: [
                  InkWell(
                    onTap: _pickTime,
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        border: Border.all(color: AppColors.border),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.schedule, size: 14, color: AppColors.textSecondary),
                          const SizedBox(width: 6),
                          Text(_scheduledTime, style: AppTypography.mono(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.sage)),
                        ],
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
                              selectedColor: AppColors.sage,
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
                    selectedColor: AppColors.sage,
                    onTap: () => setState(() => _foodTiming = food),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              // 4. Instructions & Notes (optional)
              Text('instructions / notes (optional)', style: AppTypography.labelMono),
              const SizedBox(height: 6),
              TextField(
                controller: _instructionsController,
                focusNode: _instructionsFocusNode,
                textInputAction: TextInputAction.done,
                style: AppTypography.mono(fontSize: 13, color: AppColors.textPrimary),
                decoration: const InputDecoration(
                  hintText: 'e.g. take with water, avoid dairy',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 14),

              // 5. Inventory & Refill Alert
              Text('refill alert & inventory', style: AppTypography.labelMono),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('current stock', style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary)),
                        const SizedBox(height: 4),
                        StepperControl(
                          valueText: '$_currentStock tabs',
                          onDecrement: () {
                            if (_currentStock > 1) setState(() => _currentStock--);
                          },
                          onIncrement: () => setState(() => _currentStock++),
                          accentColor: AppColors.textPrimary,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                    Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('alert when below', style: AppTypography.mono(fontSize: 12, color: AppColors.textTertiary)),
                        const SizedBox(height: 4),
                        StepperControl(
                          valueText: '$_refillThreshold tabs',
                          onDecrement: () {
                            if (_refillThreshold > 1) setState(() => _refillThreshold--);
                          },
                          onIncrement: () => setState(() => _refillThreshold++),
                          accentColor: AppColors.alertAmber,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 6. Critical Priority Toggle
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: _isCritical ? AppColors.alertRed.withValues(alpha: 0.6) : AppColors.border,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.priority_high,
                      size: 16,
                      color: _isCritical ? AppColors.alertRed : AppColors.textTertiary,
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
                              color: _isCritical ? AppColors.alertRed : AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'triggers loud continuous alarm stream',
                            style: AppTypography.mono(fontSize: 11, color: AppColors.textTertiary),
                          ),
                        ],
                      ),
                    ),
                    CompactSwitch(
                      value: _isCritical,
                      activeThumbColor: AppColors.alertRed,
                      activeTrackColor: AppColors.alertRed.withValues(alpha: 0.3),
                      onChanged: (val) => setState(() => _isCritical = val),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 7. Submit CTA
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.sage,
                    foregroundColor: AppColors.onPrimary,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _submit,
                  child: Text(
                    'save to locker',
                    style: AppTypography.mono(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.onPrimary),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickTime() async {
    final parts = _scheduledTime.split(':');
    final initial = TimeOfDay(hour: int.tryParse(parts[0]) ?? 8, minute: int.tryParse(parts[1]) ?? 30);
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (context, child) {
        final isDark = ThemeController.instance.isDarkMode;
        return Theme(
          data: isDark
              ? ThemeData.dark().copyWith(
                  colorScheme: ColorScheme.dark(
                    primary: AppColors.sage,
                    surface: AppColors.surface,
                    onSurface: AppColors.textPrimary,
                  ),
                )
              : ThemeData.light().copyWith(
                  colorScheme: ColorScheme.light(
                    primary: AppColors.sage,
                    surface: AppColors.surface,
                    onSurface: AppColors.textPrimary,
                  ),
                ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      final h = picked.hour.toString().padLeft(2, '0');
      final m = picked.minute.toString().padLeft(2, '0');
      setState(() => _scheduledTime = '$h:$m');
    }
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      HapticFeedback.heavyImpact();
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

    final med = Medicine(
      id: const Uuid().v4(),
      name: name,
      dosage: _dosageController.text.trim().isEmpty ? '1' : _dosageController.text.trim(),
      unit: _unit,
      format: _format,
      scheduledTime: _scheduledTime,
      foodTiming: _foodTiming,
      frequency: _frequency,
      currentStock: _currentStock,
      refillThreshold: _refillThreshold,
      totalQuantity: _currentStock,
      isCritical: _isCritical,
      instructions: _instructionsController.text.trim(),
      createdAt: DateTime.now(),
    );

    HapticFeedback.mediumImpact();
    widget.onSave(med);
    Navigator.pop(context);
  }
}
