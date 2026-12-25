import 'package:material_ui/material_ui.dart';
import '../../../../../domain/models/partner/hydration_profile.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

/// Opens a dialog for editing a partner's hydration target, wake/sleep, and meal pause settings.
Future<Map<String, dynamic>?> showPartnerHydrationFormDialog(
  BuildContext context, {
  required String ownerName,
  required bool isProposeMode,
  required HydrationProfile? existing,
  required String fallbackTimezoneId,
}) {
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (_) => _PartnerHydrationFormDialog(
      ownerName: ownerName,
      isProposeMode: isProposeMode,
      existing: existing,
      fallbackTimezoneId: fallbackTimezoneId,
    ),
  );
}

class _PartnerHydrationFormDialog extends StatefulWidget {
  final String ownerName;
  final bool isProposeMode;
  final HydrationProfile? existing;
  final String fallbackTimezoneId;

  const _PartnerHydrationFormDialog({
    required this.ownerName,
    required this.isProposeMode,
    required this.existing,
    required this.fallbackTimezoneId,
  });

  @override
  State<_PartnerHydrationFormDialog> createState() => _PartnerHydrationFormDialogState();
}

class _PartnerHydrationFormDialogState extends State<_PartnerHydrationFormDialog> {
  late final TextEditingController _targetCtrl;
  late final TextEditingController _wakeCtrl;
  late final TextEditingController _sleepCtrl;
  late final TextEditingController _pauseBeforeCtrl;
  late final TextEditingController _pauseAfterCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _targetCtrl = TextEditingController(text: e?.customTargetWaterMl?.toString() ?? '');
    _wakeCtrl = TextEditingController(text: e?.wakeTime ?? '07:00');
    _sleepCtrl = TextEditingController(text: e?.sleepTime ?? '23:00');
    _pauseBeforeCtrl = TextEditingController(text: '${e?.pauseBeforeMealMinutes ?? 30}');
    _pauseAfterCtrl = TextEditingController(text: '${e?.pauseAfterMealMinutes ?? 45}');
  }

  @override
  void dispose() {
    _targetCtrl.dispose();
    _wakeCtrl.dispose();
    _sleepCtrl.dispose();
    _pauseBeforeCtrl.dispose();
    _pauseAfterCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final wake = _wakeCtrl.text.trim();
    final sleep = _sleepCtrl.text.trim();
    final hhmm = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
    if (!hhmm.hasMatch(wake) || !hhmm.hasMatch(sleep)) {
      setState(() => _error = 'wake and sleep must use hh:mm');
      return;
    }
    final customRaw = _targetCtrl.text.trim();
    int? customMl;
    if (customRaw.isNotEmpty) {
      customMl = int.tryParse(customRaw);
      if (customMl == null || customMl < 500 || customMl > 6000) {
        setState(() => _error = 'custom water target must be 500-6000 ml');
        return;
      }
    }
    final before = int.tryParse(_pauseBeforeCtrl.text.trim()) ?? -1;
    final after = int.tryParse(_pauseAfterCtrl.text.trim()) ?? -1;
    if (before < 0 || before > 120 || after < 0 || after > 120) {
      setState(() => _error = 'meal pauses must be 0-120 min');
      return;
    }
    final e = widget.existing;
    Navigator.pop(context, {
      'bodyWeightKg': e?.bodyWeightKg ?? 68.0,
      'calorieTarget': e?.calorieTarget ?? 2100,
      'activityLevel': e?.activityLevel ?? 'moderate',
      'wakeTime': wake,
      'sleepTime': sleep,
      'breakfastTime': e?.breakfastTime ?? '08:00',
      'lunchTime': e?.lunchTime ?? '13:00',
      'dinnerTime': e?.dinnerTime ?? '20:00',
      'pauseBeforeMealMinutes': before,
      'pauseAfterMealMinutes': after,
      'customTargetWaterMl': customMl,
      'timezoneId': e?.timezoneId ?? widget.fallbackTimezoneId,
      if (e != null) 'expectedRev': e.serverRev,
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return AlertDialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
        side: BorderSide(color: colors.slateBlue),
      ),
      title: Text(
        "water schedule for ${widget.ownerName.toLowerCase()}",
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
            _field(_targetCtrl, 'custom daily target ml (optional)', colors, TextInputType.number),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: _field(_wakeCtrl, 'wake (hh:mm)', colors, TextInputType.text)),
                const SizedBox(width: 8),
                Expanded(child: _field(_sleepCtrl, 'sleep (hh:mm)', colors, TextInputType.text)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: _field(_pauseBeforeCtrl, 'before meal (m)', colors, TextInputType.number)),
                const SizedBox(width: 8),
                Expanded(child: _field(_pauseAfterCtrl, 'after meal (m)', colors, TextInputType.number)),
              ],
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
            backgroundColor: colors.slateBlue,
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
    String label,
    AppColorTokens colors,
    TextInputType type,
  ) {
    return TextField(
      controller: ctrl,
      keyboardType: type,
      style: AppTypography.mono(fontSize: 13, color: colors.textPrimary),
      decoration: InputDecoration(
        labelText: label,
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
