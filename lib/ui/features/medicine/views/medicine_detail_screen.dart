import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../domain/models/dose_log.dart';
import '../../../../domain/models/medicine.dart';
import '../../../../domain/models/user_settings.dart';
import '../../../../domain/utils/meal_anchor.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/compact_switch.dart';
import '../../../core/widgets/medicine_format_icon.dart';
import '../../../core/widgets/monochrome_fill_bar.dart';
import '../view_models/medicine_view_model.dart';
import 'add_medicine_modal.dart';
import 'widgets/medicine_locker_dialogs.dart';

/// Pushed v2 medicine detail screen: 14-day mosaic strip, run-out date, dynamic refill,
/// urgent reminder toggle with inline permission note, active toggle, edit, and remove.
class MedicineDetailScreen extends StatefulWidget {
  final Medicine medicine;
  final MedicineViewModel viewModel;
  final UserSettings? userSettings;

  const MedicineDetailScreen({
    super.key,
    required this.medicine,
    required this.viewModel,
    this.userSettings,
  });

  @override
  State<MedicineDetailScreen> createState() => _MedicineDetailScreenState();
}

class _MedicineDetailScreenState extends State<MedicineDetailScreen> {
  List<DoseLog> _logs = const [];
  bool _loadingLogs = true;

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    final all = await widget.viewModel.getAllDoseLogs();
    if (!mounted) return;
    setState(() {
      _logs = all.where((l) => l.medicineId == widget.medicine.id).toList();
      _loadingLogs = false;
    });
  }

  Medicine get _currentMed {
    for (final m in widget.viewModel.medicines) {
      if (m.id == widget.medicine.id) return m;
    }
    return widget.medicine;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final med = _currentMed;
        final colors = AppColors.of(context);
        final daysLeft = med.estimatedDaysLeft;
        final runOutText = daysLeft != null
            ? 'runs out ${DateFormat('MMM d').format(DateTime.now().add(Duration(days: daysLeft))).toLowerCase()}'
            : 'as needed';
        final packLabel = packLabelForFormat(med.format);

        return Scaffold(
          backgroundColor: colors.background,
          appBar: AppBar(
            title: Text(
              med.name.toLowerCase(),
              style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
            ),
            actions: [
              IconButton(
                tooltip: 'edit ${med.name}',
                onPressed: () {
                  MedicineFormModal.show(
                    context,
                    initialMedicine: med,
                    userSettings: widget.userSettings,
                    onSave: (updated) async {
                      await widget.viewModel.updateMedicine(updated);
                      if (!context.mounted) return;
                      AppFeedback.show(
                        context,
                        message: 'updated ${updated.name.toLowerCase()}',
                        icon: Icons.check_rounded,
                        accentColor: colors.sage,
                      );
                    },
                  );
                },
                icon: Icon(Icons.edit_outlined, size: 19, color: colors.slateBlue),
              ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                // Identity summary card.
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Hero(
                        tag: 'med-format-${med.id}',
                        child: MedicineFormatIcon(
                          format: med.format,
                          isUrgent: med.isCritical,
                          isMuted: !med.isActive,
                          size: 44,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              med.hasExplicitDose
                                  ? '${med.displayDose} · ${med.format.toLowerCase()}'
                                  : med.format.toLowerCase(),
                              style: AppTypography.mono(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${med.scheduledTime} · ${med.foodTiming.toLowerCase()} · ${med.frequency.toLowerCase()}',
                              style: AppTypography.sans(
                                fontSize: 12.5,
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
                // 14-day mosaic strip.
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
                          Text(
                            'last 14 days',
                            style: AppTypography.sans(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                          const Spacer(),
                          if (!_loadingLogs)
                            Text(
                              '${_takenDaysCount()} taken',
                              style: AppTypography.mono(
                                fontSize: 11.5,
                                color: colors.sage,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _FourteenDayMosaic(logs: _logs),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Stock & dynamic refill card.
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
                          Text(
                            'supply',
                            style: AppTypography.sans(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                          const Spacer(),
                          AnimatedSwitcher(
                            duration: AppMotion.durationOf(context, AppMotion.fast),
                            child: Text(
                              '${med.currentStock} left · $runOutText',
                              key: ValueKey<String>('${med.currentStock}-$runOutText'),
                              style: AppTypography.mono(
                                fontSize: 11.5,
                                color: med.isLowStock
                                    ? colors.alertAmber
                                    : colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      MonochromeFillBar(
                        progress: med.stockProgress,
                        fillColor: med.isLowStock ? colors.alertAmber : colors.sage,
                        height: 6,
                        semanticLabel: '${med.name} supply level',
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: colors.sage,
                                foregroundColor: colors.onPrimary,
                                elevation: 0,
                                minimumSize: const Size(48, 38),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: () async {
                                final add = med.effectiveRefillSize;
                                await widget.viewModel.refill(med, add);
                                if (!context.mounted) return;
                                AppFeedback.show(
                                  context,
                                  message: 'added +$add $packLabel',
                                  icon: Icons.inventory_2_outlined,
                                  accentColor: colors.sage,
                                );
                              },
                              icon: const Icon(Icons.add_rounded, size: 16),
                              label: Text(
                                'refill +${med.effectiveRefillSize} ($packLabel)',
                                style: AppTypography.sans(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: colors.onPrimary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.textPrimary,
                              minimumSize: const Size(48, 38),
                              side: BorderSide(
                                color: colors.textPrimary.withValues(alpha: 0.14),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () async {
                              final amount = await showMedicineRefillDialog(
                                context,
                                medicine: med,
                              );
                              if (amount == null || !context.mounted) return;
                              await widget.viewModel.refill(med, amount);
                              if (!context.mounted) return;
                              AppFeedback.show(
                                context,
                                message: 'added +$amount',
                                icon: Icons.check_rounded,
                                accentColor: colors.sage,
                              );
                            },
                            child: Text(
                              'custom',
                              style: AppTypography.sans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (med.instructions.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'notes',
                          style: AppTypography.sans(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          med.instructions.toLowerCase(),
                          style: AppTypography.bodySmall.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                // Reminder controls card.
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'active reminder',
                                  style: AppTypography.bodyMedium.copyWith(
                                    color: colors.textPrimary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  med.isActive ? 'reminders are on' : 'paused for now',
                                  style: AppTypography.bodySmall.copyWith(
                                    color: colors.textTertiary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          CompactSwitch(
                            semanticLabel: 'toggle ${med.name} active',
                            value: med.isActive,
                            activeTrackColor: colors.sage,
                            onChanged: (_) => widget.viewModel.toggleActive(med),
                          ),
                        ],
                      ),
                      Divider(
                        height: 10,
                        color: colors.textPrimary.withValues(alpha: 0.06),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'urgent reminder',
                                  style: AppTypography.bodyMedium.copyWith(
                                    color: colors.textPrimary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  'keeps ringing until you act; uses exact alarms',
                                  style: AppTypography.bodySmall.copyWith(
                                    color: colors.textTertiary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          CompactSwitch(
                            semanticLabel: 'toggle ${med.name} urgent reminder',
                            value: med.isCritical,
                            activeTrackColor: colors.alertRed,
                            onChanged: (next) async {
                              await widget.viewModel.updateMedicine(
                                med.copyWith(isCritical: next),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: colors.alertRed,
                      minimumSize: const Size(48, 38),
                    ),
                    onPressed: () async {
                      final confirmed = await showDeleteMedicineDialog(
                        context,
                        medicine: med,
                      );
                      if (confirmed != true || !context.mounted) return;
                      await widget.viewModel.deleteMedicine(med.id);
                      if (!context.mounted) return;
                      Navigator.of(context).pop();
                      AppFeedback.show(
                        context,
                        message: 'removed ${med.name.toLowerCase()}',
                        icon: Icons.delete_outline_rounded,
                        haptic: FeedbackHaptic.selection,
                      );
                    },
                    icon: const Icon(Icons.delete_outline_rounded, size: 17),
                    label: Text(
                      'remove medicine',
                      style: AppTypography.sans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.alertRed,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  int _takenDaysCount() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day - 13);
    final days = <String>{};
    for (final l in _logs) {
      if (l.action.toLowerCase() == 'taken' && !l.timestamp.isBefore(start)) {
        days.add('${l.timestamp.year}-${l.timestamp.month}-${l.timestamp.day}');
      }
    }
    return days.length;
  }
}

class _FourteenDayMosaic extends StatelessWidget {
  final List<DoseLog> logs;

  const _FourteenDayMosaic({required this.logs});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final today = DateTime.now();

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(14, (index) {
        final day = DateTime(today.year, today.month, today.day - (13 - index));
        final dayLogs = logs.where(
          (l) =>
              l.timestamp.year == day.year &&
              l.timestamp.month == day.month &&
              l.timestamp.day == day.day,
        );
        Color fill = colors.surfaceElevated;
        if (dayLogs.any((l) => l.action.toLowerCase() == 'taken')) {
          fill = colors.sage;
        } else if (dayLogs.any((l) => l.action.toLowerCase() == 'snooze')) {
          fill = colors.alertAmber;
        } else if (dayLogs.any((l) => l.action.toLowerCase() == 'skip')) {
          fill = colors.alertRed.withValues(alpha: 0.55);
        }

        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: AspectRatio(
              aspectRatio: 1,
              child: AnimatedContainer(
                duration: AppMotion.durationOf(context, AppMotion.medium),
                curve: AppMotion.curve,
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
