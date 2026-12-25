import 'package:material_ui/material_ui.dart';
import '../../../../../domain/models/medicine.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

/// Opens a create/edit dialog for adding or updating a partner's medicine.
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
  late final TextEditingController _unitCtrl;
  late final TextEditingController _timeCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _freqCtrl;
  late bool _isCritical;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _dosageCtrl = TextEditingController(text: e?.dosage ?? '');
    _unitCtrl = TextEditingController(text: e?.unit ?? 'mg');
    _timeCtrl = TextEditingController(text: e?.scheduledTime ?? '08:00');
    _stockCtrl = TextEditingController(text: '${e?.currentStock ?? 30}');
    _freqCtrl = TextEditingController(text: e?.frequency ?? 'daily');
    _isCritical = e?.isCritical ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _dosageCtrl.dispose();
    _unitCtrl.dispose();
    _timeCtrl.dispose();
    _stockCtrl.dispose();
    _freqCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    final dosage = _dosageCtrl.text.trim();
    final time = _timeCtrl.text.trim();
    final stock = int.tryParse(_stockCtrl.text.trim());
    if (name.isEmpty || dosage.isEmpty) {
      setState(() => _error = 'name and dosage are required');
      return;
    }
    if (!RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(time)) {
      setState(() => _error = 'use hh:mm 24-hour format (e.g. 08:30)');
      return;
    }
    if (stock == null || stock < 0 || stock > 100000) {
      setState(() => _error = 'stock must be between 0 and 100000');
      return;
    }
    Navigator.pop(context, {
      'name': name,
      'dosage': dosage,
      'unit': _unitCtrl.text.trim().isEmpty ? 'mg' : _unitCtrl.text.trim(),
      'scheduledTime': time,
      'frequency': _freqCtrl.text.trim().isEmpty ? 'daily' : _freqCtrl.text.trim(),
      'currentStock': stock,
      'isCritical': _isCritical,
      'isActive': widget.existing?.isActive ?? true,
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final verb = widget.existing == null ? 'add' : 'edit';
    return AlertDialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
        side: BorderSide(color: colors.alertAmber),
      ),
      title: Text(
        "$verb med for ${widget.ownerName.toLowerCase()}",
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
                  'will send as a proposal for approval.',
                  style: AppTypography.mono(fontSize: 11.5, color: colors.alertAmber),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _error!,
                  style: AppTypography.mono(fontSize: 11.5, color: colors.alertRed),
                ),
              ),
            _field(_nameCtrl, 'medicine name', colors),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: _field(_dosageCtrl, 'dosage', colors)),
                const SizedBox(width: 8),
                SizedBox(width: 80, child: _field(_unitCtrl, 'unit', colors)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: _field(_timeCtrl, 'time (hh:mm)', colors)),
                const SizedBox(width: 8),
                Expanded(
                  child: _field(
                    _stockCtrl,
                    'stock',
                    colors,
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _field(_freqCtrl, 'frequency (daily, weekdays, twice daily)', colors),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _isCritical,
              activeThumbColor: colors.alertRed,
              title: Text(
                'critical medication',
                style: AppTypography.mono(fontSize: 12.5, color: colors.textPrimary),
              ),
              onChanged: (v) => setState(() => _isCritical = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel', style: AppTypography.mono(color: colors.textSecondary)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.sage,
            foregroundColor: colors.onPrimary,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          ),
          onPressed: _submit,
          child: Text(
            widget.isProposeMode ? 'propose' : 'save',
            style: AppTypography.mono(fontWeight: FontWeight.w700, color: colors.onPrimary),
          ),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController ctrl,
    String hint,
    AppColorTokens colors, {
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboardType,
      style: AppTypography.mono(fontSize: 13, color: colors.textPrimary),
      decoration: InputDecoration(
        labelText: hint,
        labelStyle: AppTypography.mono(fontSize: 11, color: colors.textSecondary),
        filled: true,
        fillColor: colors.background,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: colors.border),
        ),
      ),
    );
  }
}
