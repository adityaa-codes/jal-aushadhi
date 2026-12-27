import 'package:material_ui/material_ui.dart';
import '../../../../../domain/models/medicine.dart';
import '../../../../../domain/models/user_settings.dart';
import '../../../../../domain/utils/meal_anchor.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';
import '../../../../core/widgets/compact_switch.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../../../core/widgets/themed_time_picker.dart';

/// Opens a calm create/edit dialog for adding or updating a partner's medicine using shared pickers.
Future<Map<String, dynamic>?> showPartnerMedicineFormDialog(
  BuildContext context, {
  required String ownerName,
  required bool isProposeMode,
  Medicine? existing,
}) {
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (_) => _PartnerMedicineFormDialog(
      ownerName: ownerName,
      isProposeMode: isProposeMode,
      existing: existing,
    ),
  );
}

class _PartnerMedicineFormDialog extends StatefulWidget {
  final String ownerName;
  final bool isProposeMode;
  final Medicine? existing;

  const _PartnerMedicineFormDialog({
    required this.ownerName,
    required this.isProposeMode,
    this.existing,
  });

  @override
  State<_PartnerMedicineFormDialog> createState() => _PartnerMedicineFormDialogState();
}

class _PartnerMedicineFormDialogState extends State<_PartnerMedicineFormDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _dosageCtrl;
  late final TextEditingController _stockCtrl;
  late String _unit;
  late String _time;
  late String _frequency;
  late bool _isCritical;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _dosageCtrl = TextEditingController(text: e?.dosage ?? '');
    _stockCtrl = TextEditingController(text: '${e?.currentStock ?? 30}');
    _unit = e?.unit ?? 'mg';
    _time = e?.scheduledTime ?? const UserSettings().breakfastTime;
    _frequency = e?.frequency ?? Medicine.freqDaily;
    _isCritical = e?.isCritical ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _dosageCtrl.dispose();
    _stockCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    final dosage = _dosageCtrl.text.trim();
    final stock = int.tryParse(_stockCtrl.text.trim());
    if (name.isEmpty || dosage.isEmpty) {
      setState(() => _error = 'name and dose are required');
      return;
    }
    if (stock == null || stock < 0 || stock > 100000) {
      setState(() => _error = 'stock must be between 0 and 100000');
      return;
    }
    Navigator.pop(context, {
      'name': name,
      'dosage': dosage,
      'unit': _unit,
      'scheduledTime': _time,
      'frequency': _frequency,
      'currentStock': stock,
      'isCritical': _isCritical,
      'isActive': widget.existing?.isActive ?? true,
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final verb = widget.existing == null ? 'add' : 'edit';
    final unitOptions = allowedUnitsForFormat(widget.existing?.format ?? 'pill');

    return AlertDialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        '$verb med for ${widget.ownerName.toLowerCase()}',
        style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.isProposeMode)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'sent as a suggestion for approval',
                  style: AppTypography.bodySmall.copyWith(color: colors.alertAmber),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _error!,
                  style: AppTypography.bodySmall.copyWith(color: colors.alertRed),
                ),
              ),
            TextField(
              controller: _nameCtrl,
              style: AppTypography.bodyMedium.copyWith(color: colors.textPrimary),
              decoration: const InputDecoration(hintText: 'medicine name'),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _dosageCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: AppTypography.mono(fontSize: 13, color: colors.textPrimary),
                    decoration: const InputDecoration(hintText: 'dose'),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 84,
                  child: TextField(
                    controller: _stockCtrl,
                    keyboardType: TextInputType.number,
                    style: AppTypography.mono(fontSize: 13, color: colors.textPrimary),
                    decoration: const InputDecoration(hintText: 'stock'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: unitOptions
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
            const SizedBox(height: 10),
            FocusableSurface(
              semanticLabel: 'dose time $_time',
              borderRadius: BorderRadius.circular(10),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              onTap: () => showThemedTimePicker(
                context,
                currentHhMm: _time,
                onSelected: (picked) => setState(() => _time = picked),
              ),
              child: Row(
                children: [
                  Icon(Icons.schedule_rounded, size: 16, color: colors.slateBlue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'time',
                      style: AppTypography.bodySmall.copyWith(color: colors.textSecondary),
                    ),
                  ),
                  Text(
                    _time,
                    style: AppTypography.mono(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.slateBlue,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: const [
                Medicine.freqDaily,
                Medicine.freqWeekdays,
                Medicine.freqWeekends,
                Medicine.freqAsNeeded,
              ]
                  .map(
                    (f) => CompactChip(
                      label: f,
                      isSelected: _frequency == f,
                      selectedColor: colors.sage,
                      onTap: () => setState(() => _frequency = f),
                    ),
                  )
                  .toList(),
            ),
            if (_frequency == Medicine.freqTwice) ...[
              const SizedBox(height: 6),
              Text(
                'legacy twice-daily entry · pick a frequency above to replace it',
                style: AppTypography.sans(fontSize: 11, color: colors.alertAmber),
              ),
            ],
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'urgent reminder',
                    style: AppTypography.bodySmall.copyWith(color: colors.textPrimary),
                  ),
                ),
                CompactSwitch(
                  semanticLabel: 'urgent reminder',
                  value: _isCritical,
                  activeTrackColor: colors.alertRed,
                  onChanged: (v) => setState(() => _isCritical = v),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel', style: AppTypography.sans(color: colors.textSecondary)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.sage,
            foregroundColor: colors.onPrimary,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: _submit,
          child: Text(
            widget.isProposeMode ? 'suggest' : 'save',
            style: AppTypography.sans(
              fontWeight: FontWeight.w600,
              color: colors.onPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
