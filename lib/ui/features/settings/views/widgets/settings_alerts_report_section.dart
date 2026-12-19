import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../../../core/widgets/compact_switch.dart';
import '../../../../core/widgets/tactile_pressable.dart';
import '../../view_models/settings_view_model.dart';
import 'settings_section_card.dart';

/// Offline alarm audio, tactile haptics, auto-boot reschedule, test alarm trigger, and battery guide section.
class SettingsAlertsSection extends StatelessWidget {
  final SettingsViewModel viewModel;
  final VoidCallback onOpenBatteryGuide;

  const SettingsAlertsSection({
    super.key,
    required this.viewModel,
    required this.onOpenBatteryGuide,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final s = viewModel.settings;

    return SettingsSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              'reminders & alarm audio',
              style: AppTypography.headlineSmall.copyWith(
                color: colors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          MergeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'alarm sound',
                        style: AppTypography.mono(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        'sound on silent · high-priority audio stream',
                        style: AppTypography.mono(
                          fontSize: 12,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                CompactSwitch(
                  semanticLabel: 'alarm sound',
                  value: s.soundEnabled,
                  activeThumbColor: colors.sage,
                  activeTrackColor: colors.sageMuted,
                  onChanged: (val) {
                    viewModel.updateSettings(s.copyWith(soundEnabled: val));
                    if (val) viewModel.playTapHaptic();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          MergeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'physical haptics',
                        style: AppTypography.mono(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        'tactile motor vibration patterns for doses and water reminders',
                        style: AppTypography.mono(
                          fontSize: 12,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                CompactSwitch(
                  semanticLabel: 'physical haptics',
                  value: s.hapticsEnabled,
                  activeThumbColor: colors.sage,
                  activeTrackColor: colors.sageMuted,
                  onChanged: (val) async {
                    await viewModel.updateSettings(
                      s.copyWith(hapticsEnabled: val),
                    );
                    if (val) viewModel.playSelectionHaptic();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          MergeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'reschedule alarms on reboot',
                        style: AppTypography.mono(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        'automatically restore daily reminders after device restart',
                        style: AppTypography.mono(
                          fontSize: 12,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                CompactSwitch(
                  semanticLabel: 'reschedule alarms on reboot',
                  value: s.autoRescheduleOnBoot,
                  activeThumbColor: colors.sage,
                  activeTrackColor: colors.sageMuted,
                  onChanged: (val) {
                    viewModel.updateSettings(
                      s.copyWith(autoRescheduleOnBoot: val),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: colors.surfaceElevated,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                Icon(Icons.bolt, size: 14, color: colors.sage),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'full-screen critical alarms',
                        style: AppTypography.mono(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        'alarm stream · bypasses dnd & silent mode for vital reminders',
                        style: AppTypography.mono(
                          fontSize: 11.5,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FocusableSurface(
              semanticLabel: 'Test alarm and vibration',
              shrinkWrap: false,
              borderRadius: BorderRadius.circular(6),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: colors.slateBlue),
              ),
              onTap: () async {
                final ok = await viewModel.triggerTestAlarm();
                if (context.mounted) {
                  AppFeedback.showToast(
                    context,
                    ok
                        ? 'fired alarm alert + vibration'
                        : 'unable to trigger test alarm notification',
                  );
                }
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.notifications_active_outlined,
                    size: 16,
                    color: colors.slateBlueLight,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'test alarm & vibration',
                      style: AppTypography.mono(
                        fontSize: 12.5,
                        color: colors.slateBlueLight,
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final stackButtons =
                  MediaQuery.textScalerOf(context).scale(1.0) > 1.45 ||
                  constraints.maxWidth < 260;
              final batteryBtn = SettingsActionButton(
                label: 'battery guide',
                onTap: onOpenBatteryGuide,
              );
              final rescheduleBtn = SettingsActionButton(
                label: 'reschedule all',
                onTap: () async {
                  await viewModel.rescheduleAllAlarms();
                  if (context.mounted) {
                    AppFeedback.showToast(
                      context,
                      'rescheduled all water & med alarms',
                    );
                  }
                },
              );
              if (stackButtons) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    batteryBtn,
                    const SizedBox(height: 8),
                    rescheduleBtn,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: batteryBtn),
                  const SizedBox(width: 8),
                  Expanded(child: rescheduleBtn),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// One-page clinical summary PDF preview and print trigger card.
class SettingsClinicalReportSection extends StatelessWidget {
  final VoidCallback onExportPdf;
  final bool isExporting;

  const SettingsClinicalReportSection({
    super.key,
    required this.onExportPdf,
    this.isExporting = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return SettingsSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'doctor report',
                    style: AppTypography.headlineSmall.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: colors.border),
                  ),
                  child: Text(
                    'pdf · clinical summary',
                    style: AppTypography.mono(
                      fontSize: 11,
                      color: colors.textTertiary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'export 1-page adherence summary for physician consultations',
            style: AppTypography.mono(
              fontSize: 12,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          TactilePressable(
            semanticLabel: 'Preview and print doctor PDF report',
            onTap: isExporting ? null : onExportPdf,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: isExporting ? colors.border : colors.sage,
                ),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.picture_as_pdf_outlined,
                    size: 16,
                    color: isExporting ? colors.textTertiary : colors.sageLight,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      isExporting
                          ? 'preparing clinical pdf...'
                          : 'preview & print doctor pdf',
                      style: AppTypography.mono(
                        fontSize: 12.5,
                        color: isExporting
                            ? colors.textTertiary
                            : colors.sageLight,
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
