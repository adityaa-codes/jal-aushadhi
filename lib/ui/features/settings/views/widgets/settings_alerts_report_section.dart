import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../../data/services/notification_service.dart';
import '../../../../../data/services/vibration_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/compact_switch.dart';
import '../../../../core/widgets/tactile_pressable.dart';
import '../../view_models/settings_view_model.dart';
import 'settings_section_card.dart';

/// Offline alarm audio, tactile haptics, test alarm trigger, and battery guide section.
class SettingsAlertsSection extends StatelessWidget {
  final SettingsViewModel viewModel;
  final NotificationService notificationService;
  final VibrationService vibrationService;
  final VoidCallback onOpenBatteryGuide;

  const SettingsAlertsSection({
    super.key,
    required this.viewModel,
    required this.notificationService,
    required this.vibrationService,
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
              style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
            ),
          ),
          const SizedBox(height: 12),
          Row(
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
                      style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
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
                  if (val) vibrationService.tap();
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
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
                      style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
                    ),
                  ],
                ),
              ),
              CompactSwitch(
                semanticLabel: 'physical haptics',
                value: s.hapticsEnabled,
                activeThumbColor: colors.sage,
                activeTrackColor: colors.sageMuted,
                onChanged: (val) {
                  viewModel.updateSettings(s.copyWith(hapticsEnabled: val));
                  vibrationService.setEnabled(val);
                  if (val) vibrationService.selection();
                },
              ),
            ],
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
                        style: AppTypography.mono(fontSize: 11.5, color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TactilePressable(
            semanticLabel: 'Test alarm and vibration',
            onTap: () async {
              unawaited(vibrationService.alert());
              await notificationService.showImmediateAlert(
                id: 8888,
                title: 'dose & hydration alarm test',
                body: 'loud alarm + motor pattern (bypasses silent)',
              );
              if (context.mounted) {
                AppFeedback.showToast(context, 'fired alarm alert + vibration');
              }
            },
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: colors.slateBlue),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.notifications_active_outlined, size: 16, color: colors.slateBlueLight),
                  const SizedBox(width: 8),
                  Text(
                    'test alarm & vibration',
                    style: AppTypography.mono(
                      fontSize: 12.5,
                      color: colors.slateBlueLight,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SettingsActionButton(
                  label: 'battery guide',
                  onTap: onOpenBatteryGuide,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SettingsActionButton(
                  label: 'reschedule all',
                  onTap: () async {
                    await viewModel.rescheduleAllAlarms();
                    if (context.mounted) {
                      AppFeedback.showToast(context, 'rescheduled all water & med alarms');
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One-page clinical summary PDF preview and print trigger card.
class SettingsClinicalReportSection extends StatelessWidget {
  final VoidCallback onExportPdf;

  const SettingsClinicalReportSection({super.key, required this.onExportPdf});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return SettingsSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'doctor report',
                  style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: colors.border),
                ),
                child: Text(
                  'pdf · clinical summary',
                  style: AppTypography.mono(fontSize: 11, color: colors.textTertiary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'export 1-page adherence summary for physician consultations',
            style: AppTypography.mono(fontSize: 12, color: colors.textSecondary),
          ),
          const SizedBox(height: 12),
          TactilePressable(
            semanticLabel: 'Preview and print doctor PDF report',
            onTap: onExportPdf,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: colors.sage),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.picture_as_pdf_outlined, size: 16, color: colors.sageLight),
                  const SizedBox(width: 8),
                  Text(
                    'preview & print doctor pdf',
                    style: AppTypography.mono(
                      fontSize: 12.5,
                      color: colors.sageLight,
                      fontWeight: FontWeight.w700,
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
