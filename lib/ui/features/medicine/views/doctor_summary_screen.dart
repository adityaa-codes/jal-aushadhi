import 'package:material_ui/material_ui.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../../data/repositories/water_repository.dart';
import '../../../../domain/models/dose_log.dart';
import '../../../../domain/models/medicine.dart';
import '../../../../domain/models/user_settings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../../../core/widgets/monochrome_fill_bar.dart';
import '../../../core/widgets/progress_ring.dart';

/// Opens directly on 30-day doctor summary with header range pills and visual A4 preview.
class DoctorSummaryScreen extends StatefulWidget {
  final AppDependencies? dependencies;

  const DoctorSummaryScreen({super.key, this.dependencies});

  @override
  State<DoctorSummaryScreen> createState() => _DoctorSummaryScreenState();
}

class _DoctorSummaryScreenState extends State<DoctorSummaryScreen> {
  late final AppDependencies _deps;
  int _selectedDays = 30;
  bool _loading = true;
  bool _hasLoadedOnce = false;
  bool _exporting = false;
  List<Medicine> _medicines = const [];
  List<DoseLog> _rangeLogs = const [];
  List<DailyIntakePoint> _weeklyHydration = const [];
  UserSettings _settings = const UserSettings();
  Map<String, dynamic> _adherence = const {'score': null, 'taken': 0, 'snoozed': 0, 'skipped': 0};
  Map<String, int> _skipReasons = const {};

  @override
  void initState() {
    super.initState();
    _deps = widget.dependencies ?? AppDependencies.legacyBridge();
    _loadRange(_selectedDays);
  }

  Future<void> _loadRange(int days) async {
    setState(() {
      _selectedDays = days;
      _loading = true;
    });
    final meds = await _deps.medicineRepo.getMedicines();
    final allLogs = await _deps.medicineRepo.getAllDoseLogs();
    final settings = await _deps.settingsRepo.getSettings();
    final hydration = await _deps.waterRepo.getPast7DaysIntake();

    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day - (days - 1));
    final rangeLogs = allLogs.where((l) => !l.timestamp.isBefore(start)).toList();

    final taken = rangeLogs.where((l) => l.action.toLowerCase() == 'taken').length;
    final snoozed = rangeLogs.where((l) => l.action.toLowerCase() == 'snooze').length;
    final skipped = rangeLogs.where((l) => l.action.toLowerCase() == 'skip').length;
    final reasons = <String, int>{};
    for (final log in rangeLogs) {
      if (log.action.toLowerCase() == 'skip' &&
          log.notes != null &&
          log.notes!.trim().isNotEmpty) {
        final key = log.notes!.trim().toLowerCase();
        reasons[key] = (reasons[key] ?? 0) + 1;
      }
    }
    final denom = taken + skipped;
    final score = denom > 0 ? ((taken / denom) * 100).round() : null;

    if (!mounted) return;
    setState(() {
      _medicines = meds;
      _rangeLogs = rangeLogs;
      _settings = settings;
      _weeklyHydration = hydration;
      _skipReasons = reasons;
      _adherence = {
        'score': score,
        'taken': taken,
        'snoozed': snoozed,
        'skipped': skipped,
        'days': days,
      };
      _loading = false;
      _hasLoadedOnce = true;
    });
  }

  Future<void> _sharePdf() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      await _deps.clinicalReportService.previewOrPrintReport(
        medicines: _medicines,
        doseLogs: _rangeLogs,
        adherence: _adherence,
        settings: _settings,
        weeklyHydration: _weeklyHydration,
      );
    } catch (e) {
      if (!mounted) return;
      AppFeedback.show(
        context,
        message: 'could not open pdf preview',
        icon: Icons.error_outline_rounded,
        accentColor: AppColors.of(context).alertRed,
        haptic: FeedbackHaptic.selection,
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final score = _adherence['score'] as int?;
    final waterAvg = _weeklyHydration.isEmpty
        ? 0
        : (_weeklyHydration.fold<int>(0, (s, p) => s + p.totalMl) /
                _weeklyHydration.length)
            .round();
    final activeMeds = _medicines.where((m) => m.isActive).toList();
    final maxWater = _weeklyHydration.fold<int>(
      _settings.effectiveDailyTargetMl,
      (m, p) => p.totalMl > m ? p.totalMl : m,
    );

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: Text(
          'doctor summary',
          style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [7, 30, 90].map((d) {
                    final selected = _selectedDays == d;
                    return FocusableSurface(
                      semanticLabel: '$d days',
                      semanticSelected: selected,
                      haptic: SurfaceHaptic.selection,
                      minHeight: 28,
                      minWidth: 34,
                      borderRadius: BorderRadius.circular(999),
                      decoration: BoxDecoration(
                        color: selected ? colors.slateBlueMuted : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      onTap: () => _loadRange(d),
                      child: Text(
                        '${d}d',
                        style: AppTypography.mono(
                          fontSize: 11,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? colors.slateBlue : colors.textSecondary,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: !_hasLoadedOnce
            ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
            : AnimatedOpacity(
                opacity: _loading ? 0.65 : 1.0,
                duration: AppMotion.durationOf(context, AppMotion.fast),
                child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  // Miniature visual A4 preview sheet.
                  Container(
                    padding: const EdgeInsets.all(16),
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
                                    'jal aushadhi · $_selectedDays days',
                                    style: AppTypography.headlineSmall.copyWith(
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'medicine & water summary for your visit',
                                    style: AppTypography.bodySmall.copyWith(
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ProgressRing(
                              progress: (score ?? 0) / 100.0,
                              size: 46,
                              strokeWidth: 4.5,
                              color: colors.sage,
                              child: Text(
                                score != null ? '$score%' : '--',
                                key: ValueKey<String>(
                                  score != null ? '$score%' : '--',
                                ),
                                style: AppTypography.mono(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        // Evenly spaced 3-column summary strip.
                        Row(
                          children: [
                            Expanded(
                              child: _PreviewMetricCell(
                                label: 'adherence',
                                value: score != null ? '$score%' : '--',
                                color: colors.sage,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _PreviewMetricCell(
                                label: 'water avg',
                                value: '${waterAvg}ml',
                                color: colors.slateBlue,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _PreviewMetricCell(
                                label: 'active meds',
                                value: '${activeMeds.length}',
                                color: colors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        if (_weeklyHydration.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text(
                            '7-day water sparkbars',
                            style: AppTypography.sans(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 46,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: _weeklyHydration.map((pt) {
                                final hFrac = maxWater > 0
                                    ? (pt.totalMl / maxWater).clamp(0.08, 1.0)
                                    : 0.08;
                                return Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 3),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        Expanded(
                                          child: Align(
                                            alignment: Alignment.bottomCenter,
                                            child: TweenAnimationBuilder<double>(
                                              tween: Tween<double>(
                                                begin: 0.08,
                                                end: hFrac,
                                              ),
                                              duration: AppMotion.durationOf(
                                                context,
                                                AppMotion.fill,
                                              ),
                                              curve: AppMotion.curve,
                                              builder: (context, animatedH, _) =>
                                                  FractionallySizedBox(
                                                heightFactor: animatedH,
                                                child: Container(
                                                  decoration: BoxDecoration(
                                                    color: pt.totalMl >=
                                                            _settings
                                                                .effectiveDailyTargetMl
                                                        ? colors.slateBlue
                                                        : colors.slateBlue
                                                            .withValues(alpha: 0.45),
                                                    borderRadius:
                                                        BorderRadius.circular(4),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          pt.dayLabel.substring(0, 1).toLowerCase(),
                                          style: AppTypography.mono(
                                            fontSize: 9.5,
                                            color: colors.textTertiary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                        if (activeMeds.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text(
                            'completion by medicine',
                            style: AppTypography.sans(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...activeMeds.map((med) {
                            final medLogs = _rangeLogs
                                .where((l) => l.medicineId == med.id)
                                .toList();
                            final medTaken = medLogs
                                .where((l) => l.action.toLowerCase() == 'taken')
                                .length;
                            final medSkipped = medLogs
                                .where((l) => l.action.toLowerCase() == 'skip')
                                .length;
                            final denom = medTaken + medSkipped;
                            final frac = denom > 0 ? medTaken / denom : 0.0;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${med.name.toLowerCase()} · ${med.dosage} ${med.unit}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.sans(
                                            fontSize: 12,
                                            color: colors.textPrimary,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        denom > 0 ? '${(frac * 100).round()}%' : '--',
                                        style: AppTypography.mono(
                                          fontSize: 11,
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  MonochromeFillBar(
                                    progress: frac,
                                    fillColor: colors.sage,
                                    height: 5,
                                    semanticLabel: '${med.name} adherence bar',
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                        if (_skipReasons.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            'skip reasons',
                            style: AppTypography.sans(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: _skipReasons.entries.map((e) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surfaceElevated,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${e.key} · ${e.value}',
                                  style: AppTypography.sans(
                                    fontSize: 11,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.slateBlue,
                        foregroundColor: colors.onPrimary,
                        elevation: 0,
                        minimumSize: const Size(48, 42),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _exporting ? null : _sharePdf,
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
                      label: Text(
                        _exporting ? 'preparing pdf...' : 'share / print pdf',
                        style: AppTypography.sans(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: colors.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              ),
      ),
    );
  }
}

class _PreviewMetricCell extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _PreviewMetricCell({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.sans(
              fontSize: 10.5,
              color: colors.textTertiary,
            ),
          ),
          const SizedBox(height: 2),
          AnimatedSwitcher(
            duration: AppMotion.durationOf(context, AppMotion.fast),
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.centerLeft,
              children: [...previous, ?current],
            ),
            child: Text(
              value,
              key: ValueKey<String>(value),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.mono(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
