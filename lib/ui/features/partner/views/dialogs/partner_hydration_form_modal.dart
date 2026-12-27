import 'package:material_ui/material_ui.dart';
import '../../../../../domain/models/partner/hydration_profile.dart';
import '../../../../../domain/models/user_settings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../../../core/widgets/themed_time_picker.dart';

/// Opens a calm dialog for editing a partner's water target, wake/sleep pickers, and meal-pause chips.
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
  late String _wakeTime;
  late String _sleepTime;
  late int _pauseBefore;
  late int _pauseAfter;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _targetCtrl = TextEditingController(text: e?.customTargetWaterMl?.toString() ?? '');
    _wakeTime = e?.wakeTime ?? '07:00';
    _sleepTime = e?.sleepTime ?? '23:00';
    _pauseBefore = e?.pauseBeforeMealMinutes ?? 30;
    _pauseAfter = e?.pauseAfterMealMinutes ?? 45;
  }

  @override
  void dispose() {
    _targetCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final customRaw = _targetCtrl.text.trim();
    int? customMl;
    if (customRaw.isNotEmpty) {
      customMl = int.tryParse(customRaw);
      if (customMl == null || customMl < 500 || customMl > 6000) {
        setState(() => _error = 'daily water goal must be 500 to 6000 ml');
        return;
      }
    }
    final e = widget.existing;
    const defaults = UserSettings();
    Navigator.pop(context, {
      'bodyWeightKg': e?.bodyWeightKg ?? defaults.bodyWeightKg,
      'calorieTarget': e?.calorieTarget ?? defaults.calorieTarget,
      'activityLevel': e?.activityLevel ?? defaults.activityLevel,
      'wakeTime': _wakeTime,
      'sleepTime': _sleepTime,
      'breakfastTime': e?.breakfastTime ?? defaults.breakfastTime,
      'lunchTime': e?.lunchTime ?? defaults.lunchTime,
      'dinnerTime': e?.dinnerTime ?? defaults.dinnerTime,
      'pauseBeforeMealMinutes': _pauseBefore,
      'pauseAfterMealMinutes': _pauseAfter,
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        'water schedule for ${widget.ownerName.toLowerCase()}',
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
              controller: _targetCtrl,
              keyboardType: TextInputType.number,
              style: AppTypography.mono(fontSize: 13, color: colors.textPrimary),
              decoration: const InputDecoration(hintText: 'daily goal ml (optional)'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FocusableSurface(
                    semanticLabel: 'wake time $_wakeTime',
                    borderRadius: BorderRadius.circular(10),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    onTap: () => showThemedTimePicker(
                      context,
                      currentHhMm: _wakeTime,
                      onSelected: (t) => setState(() => _wakeTime = t),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('wake', style: AppTypography.sans(fontSize: 11, color: colors.textTertiary)),
                        Text(
                          _wakeTime,
                          style: AppTypography.mono(fontSize: 13, fontWeight: FontWeight.w600, color: colors.slateBlue),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FocusableSurface(
                    semanticLabel: 'sleep time $_sleepTime',
                    borderRadius: BorderRadius.circular(10),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    onTap: () => showThemedTimePicker(
                      context,
                      currentHhMm: _sleepTime,
                      onSelected: (t) => setState(() => _sleepTime = t),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('sleep', style: AppTypography.sans(fontSize: 11, color: colors.textTertiary)),
                        Text(
                          _sleepTime,
                          style: AppTypography.mono(fontSize: 13, fontWeight: FontWeight.w600, color: colors.slateBlue),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'before meals',
              style: AppTypography.sans(fontSize: 12, color: colors.textSecondary),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: const [0, 15, 30, 45]
                  .map(
                    (m) => CompactChip(
                      label: m == 0 ? 'off' : '${m}m',
                      isSelected: _pauseBefore == m,
                      selectedColor: colors.alertAmber,
                      onTap: () => setState(() => _pauseBefore = m),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 10),
            Text(
              'after meals',
              style: AppTypography.sans(fontSize: 12, color: colors.textSecondary),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: const [15, 30, 45, 60]
                  .map(
                    (m) => CompactChip(
                      label: '${m}m',
                      isSelected: _pauseAfter == m,
                      selectedColor: colors.alertAmber,
                      onTap: () => setState(() => _pauseAfter = m),
                    ),
                  )
                  .toList(),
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
            backgroundColor: colors.slateBlue,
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
