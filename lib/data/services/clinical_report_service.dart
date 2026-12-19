import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show ByteData, rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../domain/models/dose_log.dart';
import '../../domain/models/medicine.dart';
import '../../domain/models/user_settings.dart';
import '../repositories/water_repository.dart';

typedef PdfLayoutHandler = Future<void> Function(
  LayoutCallback onLayout,
  String name,
);

typedef AssetFontLoader = Future<ByteData> Function(String assetPath);

class ClinicalReportService {
  static ClinicalReportService instance = ClinicalReportService();

  static const List<String> _fallbackFontPaths = [
    'assets/fonts/NotoSans-Regular.ttf',
    'assets/fonts/NotoSansDevanagari-Regular.ttf',
    'assets/fonts/NotoSansArabic-Regular.ttf',
    'assets/fonts/NotoSansJP-Regular.ttf',
  ];

  final AssetFontLoader _fontLoader;
  final PdfLayoutHandler _layoutHandler;

  ClinicalReportService({
    AssetFontLoader? fontLoader,
    PdfLayoutHandler? layoutHandler,
  }) : _fontLoader = fontLoader ?? rootBundle.load,
       _layoutHandler =
           layoutHandler ??
           ((onLayout, name) => Printing.layoutPdf(onLayout: onLayout, name: name));

  pw.Font? _cachedRegularFont;
  pw.Font? _cachedBoldFont;
  List<pw.Font>? _cachedFallbackFonts;

  Future<({pw.Font regular, pw.Font bold, List<pw.Font> fallback})> _loadFonts() async {
    if (_cachedRegularFont != null &&
        _cachedBoldFont != null &&
        _cachedFallbackFonts != null) {
      return (
        regular: _cachedRegularFont!,
        bold: _cachedBoldFont!,
        fallback: _cachedFallbackFonts!,
      );
    }

    final fallback = <pw.Font>[];
    for (final path in _fallbackFontPaths) {
      try {
        final data = await _fontLoader(path);
        fallback.add(pw.Font.ttf(data));
      } catch (e) {
        if (kDebugMode) {
          debugPrint('ClinicalReportService: fallback font skip ($path): $e');
        }
      }
    }
    _cachedFallbackFonts = fallback;

    try {
      final regData = await _fontLoader('assets/fonts/SpaceMono-Regular.ttf');
      final boldData = await _fontLoader('assets/fonts/SpaceMono-Bold.ttf');
      _cachedRegularFont = pw.Font.ttf(regData);
      _cachedBoldFont = pw.Font.ttf(boldData);
      return (
        regular: _cachedRegularFont!,
        bold: _cachedBoldFont!,
        fallback: fallback,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('ClinicalReportService: SpaceMono asset fallback ($e)');
      }
      return (
        regular: pw.Font.courier(),
        bold: pw.Font.courierBold(),
        fallback: fallback,
      );
    }
  }

  /// Generates and previews/prints a clinical PDF summary.
  Future<void> previewOrPrintReport({
    required List<Medicine> medicines,
    required List<DoseLog> doseLogs,
    required Map<String, dynamic> adherence,
    required UserSettings settings,
    List<DailyIntakePoint> weeklyHydration = const [],
  }) async {
    final doc = await generatePdf(
      medicines: medicines,
      doseLogs: doseLogs,
      adherence: adherence,
      settings: settings,
      weeklyHydration: weeklyHydration,
    );

    await _layoutHandler(
      (PdfPageFormat format) async => doc.save(),
      'jal_aushadhi_clinical_summary',
    );
  }

  /// Formats an adherence score map entry cleanly, returning `'--'` when missing.
  static String formatAdherenceScore(Map<String, dynamic> adherence) {
    final rawScore = adherence['score'];
    return rawScore != null ? '$rawScore%' : '--';
  }

  /// Summarizes 7-day hydration logs against the daily target.
  static ({
    int totalDays,
    int loggedDays,
    int averageMl,
    int targetsMet,
    int latestMl,
  }) summarizeWeeklyHydration(
    List<DailyIntakePoint> points,
    int dailyTargetMl,
  ) {
    if (points.isEmpty) {
      return (
        totalDays: 0,
        loggedDays: 0,
        averageMl: 0,
        targetsMet: 0,
        latestMl: 0,
      );
    }
    var sum = 0;
    var loggedDays = 0;
    var targetsMet = 0;
    for (final p in points) {
      sum += p.totalMl;
      if (p.totalMl > 0) loggedDays++;
      if (dailyTargetMl > 0 && p.totalMl >= dailyTargetMl) targetsMet++;
    }
    return (
      totalDays: points.length,
      loggedDays: loggedDays,
      averageMl: (sum / points.length).round(),
      targetsMet: targetsMet,
      latestMl: points.last.totalMl,
    );
  }

  /// Splits medicines into active/paused lists and sorts dose logs newest-first.
  static ({
    List<Medicine> activeMedicines,
    List<Medicine> pausedMedicines,
    List<DoseLog> sortedLogs,
  }) prepareReportData({
    required List<Medicine> medicines,
    required List<DoseLog> doseLogs,
  }) {
    final activeMedicines = medicines.where((m) => m.isActive).toList();
    final pausedMedicines = medicines.where((m) => !m.isActive).toList();
    final sortedLogs = List<DoseLog>.from(doseLogs)
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return (
      activeMedicines: activeMedicines,
      pausedMedicines: pausedMedicines,
      sortedLogs: sortedLogs,
    );
  }

  pw.TextStyle _textStyle({
    required pw.Font font,
    required List<pw.Font> fallback,
    required double fontSize,
    PdfColor? color,
  }) {
    return pw.TextStyle(
      font: font,
      fontFallback: fallback,
      fontSize: fontSize,
      color: color,
    );
  }

  /// Builds the pw.Document for printing or file export.
  Future<pw.Document> generatePdf({
    required List<Medicine> medicines,
    required List<DoseLog> doseLogs,
    required Map<String, dynamic> adherence,
    required UserSettings settings,
    List<DailyIntakePoint> weeklyHydration = const [],
  }) async {
    final fonts = await _loadFonts();
    final regularFont = fonts.regular;
    final boldFont = fonts.bold;
    final fallbackFonts = fonts.fallback;

    final pdf = pw.Document(
      theme: pw.ThemeData.withFont(
        base: regularFont,
        bold: boldFont,
        fontFallback: fallbackFonts,
      ),
    );
    final now = DateTime.now();
    final dateStr = DateFormat('yyyy-MM-dd HH:mm').format(now);

    final scoreDisplay = formatAdherenceScore(adherence);
    final taken = adherence['taken'] ?? 0;
    final snoozed = adherence['snoozed'] ?? 0;
    final skipped = adherence['skipped'] ?? 0;

    final targetMl = settings.effectiveDailyTargetMl;
    final hydrationSummary = summarizeWeeklyHydration(weeklyHydration, targetMl);

    final prepared = prepareReportData(medicines: medicines, doseLogs: doseLogs);
    final activeMedicines = prepared.activeMedicines;
    final pausedMedicines = prepared.pausedMedicines;
    final sortedLogs = prepared.sortedLogs;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context ctx) => [
          // 1. Header
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'JAL-AUSHADHI · CLINICAL ADHERENCE SUMMARY',
                    style: _textStyle(
                      font: boldFont,
                      fallback: fallbackFonts,
                      fontSize: 13,
                      color: PdfColors.blueGrey900,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Confidential Patient Medication & Hydration Report',
                    style: _textStyle(
                      font: regularFont,
                      fallback: fallbackFonts,
                      fontSize: 9.5,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'Generated: $dateStr',
                    style: _textStyle(
                      font: regularFont,
                      fallback: fallbackFonts,
                      fontSize: 8.5,
                      color: PdfColors.grey700,
                    ),
                  ),
                  pw.Text(
                    'Offline Vault · Pure Local Records',
                    style: _textStyle(
                      font: regularFont,
                      fallback: fallbackFonts,
                      fontSize: 8,
                      color: PdfColors.green800,
                    ),
                  ),
                ],
              ),
            ],
          ),
          pw.Divider(thickness: 1, color: PdfColors.grey400),
          pw.SizedBox(height: 12),

          // 2. Summary Metrics Cards
          pw.Row(
            children: [
              _buildMetricBox(
                'ADHERENCE RATE',
                scoreDisplay,
                'Weekly Compliance',
                PdfColors.green800,
                regularFont,
                boldFont,
                fallbackFonts,
              ),
              pw.SizedBox(width: 8),
              _buildMetricBox(
                'INTAKE RECORD',
                '$taken taken',
                '$snoozed snooze · $skipped skip',
                PdfColors.blueGrey800,
                regularFont,
                boldFont,
                fallbackFonts,
              ),
              pw.SizedBox(width: 8),
              _buildMetricBox(
                '7-DAY HYDRATION AVG',
                hydrationSummary.totalDays > 0
                    ? '${hydrationSummary.averageMl} ml/d'
                    : '$targetMl ml goal',
                hydrationSummary.totalDays > 0
                    ? '${hydrationSummary.targetsMet}/${hydrationSummary.totalDays} days ≥ $targetMl ml'
                    : (settings.customTargetWaterMl != null
                        ? 'Custom Override'
                        : '${settings.bodyWeightKg.round()}kg · ${settings.calorieTarget} kcal'),
                PdfColors.teal800,
                regularFont,
                boldFont,
                fallbackFonts,
              ),
              pw.SizedBox(width: 8),
              _buildMetricBox(
                'ACTIVE DRUGS',
                '${activeMedicines.length}',
                '${activeMedicines.where((m) => m.isCritical).length} life-critical',
                PdfColors.indigo800,
                regularFont,
                boldFont,
                fallbackFonts,
              ),
            ],
          ),
          pw.SizedBox(height: 16),

          // 3. 7-Day Hydration Intake Summary (when recorded)
          if (weeklyHydration.isNotEmpty) ...[
            pw.Text(
              '7-DAY HYDRATION LOG SUMMARY (TARGET: $targetMl ML/DAY)',
              style: _textStyle(
                font: boldFont,
                fallback: fallbackFonts,
                fontSize: 10.5,
                color: PdfColors.blueGrey900,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: ['DAY', 'DATE', 'INTAKE', 'TARGET ATTAINMENT'],
              headerStyle: _textStyle(
                font: boldFont,
                fallback: fallbackFonts,
                fontSize: 8,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.teal800),
              cellStyle: _textStyle(
                font: regularFont,
                fallback: fallbackFonts,
                fontSize: 7.5,
              ),
              cellAlignment: pw.Alignment.centerLeft,
              data: weeklyHydration.map((point) {
                final pct = targetMl > 0
                    ? ((point.totalMl / targetMl) * 100).round()
                    : 0;
                return [
                  point.dayLabel.toUpperCase(),
                  DateFormat('yyyy-MM-dd').format(point.date),
                  '${point.totalMl} ml',
                  '$pct% ($targetMl ml goal)',
                ];
              }).toList(),
            ),
            pw.SizedBox(height: 16),
          ],

          // 4. Active Medication Prescriptions Table
          pw.Text(
            'ACTIVE PRESCRIPTION SCHEDULE',
            style: _textStyle(
              font: boldFont,
              fallback: fallbackFonts,
              fontSize: 10.5,
              color: PdfColors.blueGrey900,
            ),
          ),
          pw.SizedBox(height: 6),
          if (activeMedicines.isEmpty)
            pw.Text(
              'No active prescriptions.',
              style: _textStyle(
                font: regularFont,
                fallback: fallbackFonts,
                fontSize: 9,
                color: PdfColors.grey700,
              ),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: ['MEDICINE', 'DOSAGE & UNIT', 'SCHEDULE', 'RELATION', 'STATUS', 'STOCK'],
              headerStyle: _textStyle(
                font: boldFont,
                fallback: fallbackFonts,
                fontSize: 8,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
              cellStyle: _textStyle(
                font: regularFont,
                fallback: fallbackFonts,
                fontSize: 7.5,
              ),
              cellAlignment: pw.Alignment.centerLeft,
              data: activeMedicines.map((m) {
                final statusText = m.isCritical ? 'CRITICAL' : 'ACTIVE';
                return [
                  m.name.toUpperCase(),
                  '${m.dosage} ${m.unit} (${m.format})',
                  '${m.scheduledTime} · ${m.frequency}',
                  m.foodTiming,
                  statusText,
                  '${m.currentStock} left (${m.estimatedSupplyLabel})',
                ];
              }).toList(),
            ),
          if (pausedMedicines.isNotEmpty) ...[
            pw.SizedBox(height: 6),
            pw.Text(
              'Paused prescriptions (${pausedMedicines.length}): ${pausedMedicines.map((m) => m.name).join(', ')}',
              style: _textStyle(
                font: regularFont,
                fallback: fallbackFonts,
                fontSize: 8,
                color: PdfColors.grey700,
              ),
            ),
          ],
          pw.SizedBox(height: 16),

          // 5. Recent Intake Logs Table (last 20 logs)
          pw.Text(
            'RECENT DOSE VERIFICATION LOGS',
            style: _textStyle(
              font: boldFont,
              fallback: fallbackFonts,
              fontSize: 10.5,
              color: PdfColors.blueGrey900,
            ),
          ),
          pw.SizedBox(height: 6),
          if (sortedLogs.isEmpty)
            pw.Text(
              'No recent dose events logged.',
              style: _textStyle(
                font: regularFont,
                fallback: fallbackFonts,
                fontSize: 9,
                color: PdfColors.grey700,
              ),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: ['LOGGED TIME', 'MEDICATION', 'DOSE', 'ACTION', 'NOTES'],
              headerStyle: _textStyle(
                font: boldFont,
                fallback: fallbackFonts,
                fontSize: 8,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.grey800),
              cellStyle: _textStyle(
                font: regularFont,
                fallback: fallbackFonts,
                fontSize: 7.5,
              ),
              data: sortedLogs.take(20).map((l) {
                final time = DateFormat('yyyy-MM-dd HH:mm').format(l.timestamp);
                return [
                  time,
                  l.medicineName.toUpperCase(),
                  '${l.dosage}${l.unit}',
                  l.action.toUpperCase(),
                  l.notes ?? '-',
                ];
              }).toList(),
            ),

          pw.SizedBox(height: 20),

          // 6. Clinical Disclaimer
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
            ),
            child: pw.Text(
              'CLINICAL NOTICE: This report is compiled from user-recorded offline inputs within Jal-Aushadhi. '
              'It does not constitute formal hospital diagnosis or clinical laboratory analysis. '
              'Patients and physicians should verify all prescriptions before adjusting dosage regimens.',
              style: _textStyle(
                font: regularFont,
                fallback: fallbackFonts,
                fontSize: 7.5,
                color: PdfColors.grey700,
              ),
            ),
          ),
        ],
      ),
    );

    return pdf;
  }

  pw.Widget _buildMetricBox(
    String label,
    String value,
    String subtext,
    PdfColor accent,
    pw.Font regularFont,
    pw.Font boldFont,
    List<pw.Font> fallbackFonts,
  ) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey300),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: _textStyle(
                font: boldFont,
                fallback: fallbackFonts,
                fontSize: 7,
                color: accent,
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              value,
              style: _textStyle(
                font: boldFont,
                fallback: fallbackFonts,
                fontSize: 12.5,
                color: PdfColors.black,
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              subtext,
              style: _textStyle(
                font: regularFont,
                fallback: fallbackFonts,
                fontSize: 7,
                color: PdfColors.grey600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
