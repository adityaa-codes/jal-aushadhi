import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/compact_switch.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../../../core/widgets/icon_tile_badge.dart';
import '../view_models/settings_view_model.dart';

/// Calm v2 `reminders & sound` page with sound, vibrate, test alert, and collapsible
/// `reminders not ringing?` battery help (no auto-reschedule-on-reboot toggle).
class RemindersSoundScreen extends StatefulWidget {
  final SettingsViewModel viewModel;

  const RemindersSoundScreen({super.key, required this.viewModel});

  @override
  State<RemindersSoundScreen> createState() => _RemindersSoundScreenState();
}

class _RemindersSoundScreenState extends State<RemindersSoundScreen> {
  bool _showHelp = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final s = vm.settings;
        final colors = AppColors.of(context);

        return Scaffold(
          backgroundColor: colors.background,
          appBar: AppBar(
            title: Text(
              'reminders & sound',
              style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
            ),
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          IconTileBadge(
                            icon: Icons.volume_up_outlined,
                            color: colors.slateBlue,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'reminder sound',
                              style: AppTypography.bodyMedium.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          CompactSwitch(
                            semanticLabel: 'toggle reminder sound',
                            value: s.soundEnabled,
                            activeTrackColor: colors.slateBlue,
                            onChanged: (v) =>
                                vm.updateSettings(s.copyWith(soundEnabled: v)),
                          ),
                        ],
                      ),
                      Divider(
                        height: 8,
                        color: colors.textPrimary.withValues(alpha: 0.06),
                      ),
                      Row(
                        children: [
                          IconTileBadge(
                            icon: Icons.vibration_rounded,
                            color: colors.sage,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'vibration',
                              style: AppTypography.bodyMedium.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          CompactSwitch(
                            semanticLabel: 'toggle vibration',
                            value: s.hapticsEnabled,
                            activeTrackColor: colors.sage,
                            onChanged: (v) =>
                                vm.updateSettings(s.copyWith(hapticsEnabled: v)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.slateBlueMuted,
                      foregroundColor: colors.slateBlue,
                      elevation: 0,
                      minimumSize: const Size(48, 40),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () async {
                      final ok = await vm.triggerTestAlarm();
                      if (!context.mounted) return;
                      AppFeedback.show(
                        context,
                        message: ok ? 'test alert sent' : 'could not send test alert',
                        icon: Icons.notifications_active_outlined,
                        accentColor: ok ? colors.slateBlue : colors.alertRed,
                        haptic: ok
                            ? FeedbackHaptic.success
                            : FeedbackHaptic.selection,
                      );
                    },
                    icon: const Icon(Icons.notifications_active_outlined, size: 17),
                    label: Text(
                      'send test alert',
                      style: AppTypography.sans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.slateBlue,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FocusableSurface(
                        semanticLabel: 'reminders not ringing help',
                        shrinkWrap: false,
                        haptic: SurfaceHaptic.selection,
                        onTap: () => setState(() => _showHelp = !_showHelp),
                        child: Row(
                          children: [
                            IconTileBadge(
                              icon: Icons.help_outline_rounded,
                              color: colors.alertAmber,
                              size: 28,
                              iconSize: 15,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'reminders not ringing?',
                                style: AppTypography.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            AnimatedRotation(
                              turns: _showHelp ? 0.5 : 0.0,
                              duration:
                                  AppMotion.durationOf(context, AppMotion.fast),
                              curve: AppMotion.curve,
                              child: Icon(
                                Icons.keyboard_arrow_down_rounded,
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
                        child: !_showHelp
                            ? const SizedBox(width: double.infinity, height: 0)
                            : Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Text(
                                  '1. allow notifications for jal aushadhi in phone settings.\n'
                                  '2. set battery use to unrestricted so reminders stay on time.\n'
                                  '3. allow exact alarms if you turn on urgent reminders for a medicine.\n'
                                  'reminders restore automatically after a phone restart.',
                                  style: AppTypography.bodySmall.copyWith(
                                    color: colors.textSecondary,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
