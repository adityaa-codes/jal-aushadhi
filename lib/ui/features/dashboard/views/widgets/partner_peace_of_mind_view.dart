import 'package:material_ui/material_ui.dart';
import '../../../../../domain/models/partner/partner_link.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../../../core/widgets/icon_tile_badge.dart';
import '../../../../core/widgets/monochrome_fill_bar.dart';
import '../../../partner/view_models/partner_view_model.dart';
import '../../../partner/views/partner_alerts_screen.dart';
import '../../../partner/views/partner_detail_screen.dart';

/// Calm inline `partner peace of mind` card view rendered on `today` when viewing a linked peer.
class PartnerPeaceOfMindView extends StatefulWidget {
  final PartnerViewModel partnerVm;
  final PartnerLink link;
  final int graceMinutes;

  const PartnerPeaceOfMindView({
    super.key,
    required this.partnerVm,
    required this.link,
    this.graceMinutes = 30,
  });

  @override
  State<PartnerPeaceOfMindView> createState() => _PartnerPeaceOfMindViewState();
}

class _PartnerPeaceOfMindViewState extends State<PartnerPeaceOfMindView> {
  bool _checkInSent = false;

  @override
  void didUpdateWidget(covariant PartnerPeaceOfMindView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.link.id != widget.link.id && _checkInSent) {
      _checkInSent = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final partnerVm = widget.partnerVm;
    final link = widget.link;
    final graceMinutes = widget.graceMinutes;
    final colors = AppColors.of(context);
    final peerName = link.peerDisplayName.trim().toLowerCase();
    final now = DateTime.now();
    final todayMeds = partnerVm.partnerMedicines
        .where((m) => m.isActive && m.isScheduledOn(now))
        .toList()
      ..sort((a, b) => a.scheduledTime.compareTo(b.scheduledTime));

    final todayDoseLogs = partnerVm.partnerDoseLogs.where((l) {
      return l.timestamp.year == now.year &&
          l.timestamp.month == now.month &&
          l.timestamp.day == now.day;
    }).toList();

    final overdueMeds = todayMeds.where((m) {
      final hasLog = todayDoseLogs.any((l) => l.medicineId == m.id);
      if (hasLog) return false;
      final parts = m.scheduledTime.split(':');
      if (parts.length != 2) return false;
      final hour = int.tryParse(parts[0]) ?? 0;
      final min = int.tryParse(parts[1]) ?? 0;
      final due = DateTime(now.year, now.month, now.day, hour, min);
      return now.difference(due).inMinutes >= graceMinutes;
    }).toList();

    final morningMeds = todayMeds.where((m) => _hourOf(m.scheduledTime) < 12).toList();
    final afternoonMeds = todayMeds
        .where((m) => _hourOf(m.scheduledTime) >= 12 && _hourOf(m.scheduledTime) < 17)
        .toList();
    final eveningMeds = todayMeds.where((m) => _hourOf(m.scheduledTime) >= 17).toList();

    final waterMl = partnerVm.partnerWaterLogs
        .where((w) =>
            w.timestamp.year == now.year &&
            w.timestamp.month == now.month &&
            w.timestamp.day == now.day)
        .fold<int>(0, (sum, w) => sum + w.amountMl);
    final targetMl =
        partnerVm.partnerHydrationProfile?.customTargetWaterMl ?? 2200;
    final waterProgress = targetMl > 0 ? (waterMl / targetMl).clamp(0.0, 1.0) : 0.0;
    final unreadCount = partnerVm.unreadAlertsCount;

    final isOverdue = overdueMeds.isNotEmpty;
    final firstOverdue = isOverdue ? overdueMeds.first : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Peace-of-mind hero card.
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isOverdue ? colors.alertAmberMuted : colors.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconTileBadge(
                    icon: isOverdue
                        ? Icons.schedule_rounded
                        : Icons.verified_user_outlined,
                    color: isOverdue ? colors.alertAmber : colors.sage,
                    backgroundColor: (isOverdue ? colors.alertAmber : colors.sage)
                        .withValues(alpha: 0.16),
                    size: 38,
                    iconSize: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isOverdue
                              ? '${firstOverdue!.name.toLowerCase()} overdue'
                              : '$peerName is on track',
                          style: AppTypography.headlineSmall.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isOverdue
                              ? '${firstOverdue!.scheduledTime} · ${link.peerTimezoneId.toLowerCase()}'
                              : '${todayDoseLogs.where((l) => l.action == 'taken').length}/${todayMeds.length} doses logged today',
                          style: AppTypography.mono(
                            fontSize: 11.5,
                            color: isOverdue
                                ? colors.alertAmber
                                : colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _checkInSent
                        ? colors.sage
                        : (isOverdue ? colors.alertAmber : colors.slateBlue),
                    foregroundColor: colors.onPrimary,
                    elevation: 0,
                    minimumSize: const Size(48, 40),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    final ok = await partnerVm.sendNudge(
                      linkId: link.id,
                      kind: 'gentle',
                    );
                    if (!context.mounted) return;
                    if (ok) {
                      setState(() => _checkInSent = true);
                    }
                    AppFeedback.show(
                      context,
                      message: ok
                          ? 'gentle check-in sent to $peerName'
                          : (partnerVm.errorMessage ?? 'could not send check-in'),
                      icon: ok
                          ? Icons.favorite_outline_rounded
                          : Icons.error_outline_rounded,
                      accentColor: ok ? colors.sage : colors.alertRed,
                      haptic: ok
                          ? FeedbackHaptic.success
                          : FeedbackHaptic.selection,
                    );
                  },
                  icon: AnimatedSwitcher(
                    duration: AppMotion.durationOf(context, AppMotion.fast),
                    child: Icon(
                      _checkInSent
                          ? Icons.check_rounded
                          : Icons.waving_hand_outlined,
                      key: ValueKey<bool>(_checkInSent),
                      size: 15,
                    ),
                  ),
                  label: AnimatedSwitcher(
                    duration: AppMotion.durationOf(context, AppMotion.fast),
                    child: Text(
                      _checkInSent
                          ? 'gentle check-in sent'
                          : 'send gentle check-in',
                      key: ValueKey<bool>(_checkInSent),
                      style: AppTypography.sans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.onPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // 3-step day rhythm timeline.
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              _RhythmDotStep(
                icon: Icons.wb_twilight_rounded,
                label: 'morning',
                total: morningMeds.length,
                done: _doneCount(morningMeds, todayDoseLogs),
              ),
              _RhythmConnector(colors: colors),
              _RhythmDotStep(
                icon: Icons.wb_sunny_rounded,
                label: 'afternoon',
                total: afternoonMeds.length,
                done: _doneCount(afternoonMeds, todayDoseLogs),
              ),
              _RhythmConnector(colors: colors),
              _RhythmDotStep(
                icon: Icons.nights_stay_rounded,
                label: 'evening',
                total: eveningMeds.length,
                done: _doneCount(eveningMeds, todayDoseLogs),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Partner water summary bar.
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.water_drop_rounded, size: 15, color: colors.slateBlue),
                  const SizedBox(width: 6),
                  Text(
                    'water today',
                    style: AppTypography.sans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$waterMl / $targetMl ml',
                    style: AppTypography.mono(
                      fontSize: 12,
                      color: colors.slateBlue,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              MonochromeFillBar(
                progress: waterProgress,
                fillColor: colors.slateBlue,
                height: 6,
                semanticLabel: '$peerName water progress',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FocusableSurface(
                semanticLabel: 'open more partner actions',
                borderRadius: BorderRadius.circular(12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                onTap: () {
                  Navigator.push<void>(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => PartnerDetailScreen(
                        viewModel: partnerVm,
                        link: link,
                      ),
                    ),
                  );
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.tune_rounded, size: 15, color: colors.textSecondary),
                    const SizedBox(width: 6),
                    Text(
                      'more actions',
                      style: AppTypography.sans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FocusableSurface(
                semanticLabel: 'open partner alerts',
                borderRadius: BorderRadius.circular(12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                onTap: () {
                  Navigator.push<void>(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => PartnerAlertsScreen(viewModel: partnerVm),
                    ),
                  );
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.notifications_none_rounded,
                      size: 15,
                      color: unreadCount > 0 ? colors.alertAmber : colors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      unreadCount > 0 ? 'alerts ($unreadCount)' : 'alerts',
                      style: AppTypography.sans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: unreadCount > 0 ? colors.alertAmber : colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  static int _hourOf(String hhmm) {
    final parts = hhmm.split(':');
    return parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 8) : 8;
  }

  static int _doneCount(List<dynamic> meds, List<dynamic> logs) {
    var count = 0;
    for (final med in meds) {
      if (logs.any((l) => l.medicineId == med.id && l.action == 'taken')) {
        count++;
      }
    }
    return count;
  }
}

class _RhythmConnector extends StatelessWidget {
  final AppColorTokens colors;

  const _RhythmConnector({required this.colors});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        height: 2,
        margin: const EdgeInsets.only(bottom: 18),
        color: colors.textPrimary.withValues(alpha: 0.08),
      ),
    );
  }
}

class _RhythmDotStep extends StatelessWidget {
  final IconData icon;
  final String label;
  final int total;
  final int done;

  const _RhythmDotStep({
    required this.icon,
    required this.label,
    required this.total,
    required this.done,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final complete = total > 0 && done >= total;
    final accent = complete ? colors.sage : colors.textTertiary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: AppMotion.durationOf(context, AppMotion.medium),
          curve: AppMotion.curve,
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: complete ? colors.sageMuted : colors.surfaceElevated,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: AnimatedSwitcher(
            duration: AppMotion.durationOf(context, AppMotion.fast),
            switchInCurve: AppMotion.popCurve,
            child: Icon(
              complete ? Icons.check_rounded : icon,
              key: ValueKey<bool>(complete),
              size: 15,
              color: accent,
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: AppTypography.sans(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: colors.textSecondary,
          ),
        ),
        Text(
          total == 0 ? '-' : '$done/$total',
          style: AppTypography.mono(
            fontSize: 10.5,
            color: colors.textTertiary,
          ),
        ),
      ],
    );
  }
}
