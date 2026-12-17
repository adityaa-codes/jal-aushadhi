import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../domain/models/medicine.dart';
import '../../domain/models/dose_log.dart';
import '../../domain/models/user_settings.dart';

class ClinicalReportService {
  static final ClinicalReportService instance = ClinicalReportService._();
  ClinicalReportService._();

  /// Generates and previews/prints a clinical PDF summary
  Future<void> previewOrPrintReport({
    required BuildContext context,
    required List<Medicine> medicines,
    required List<DoseLog> doseLogs,
    required Map<String, dynamic> adherence,
    required UserSettings settings,
  }) async {
    final doc = await generatePdf(
      medicines: medicines,
      doseLogs: doseLogs,
      adherence: adherence,
      settings: settings,
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
      name: 'jal_aushadhi_clinical_summary',
    );
  }

  /// Builds the pw.Document for printing or file export
  Future<pw.Document> generatePdf({
    required List<Medicine> medicines,
    required List<DoseLog> doseLogs,
    required Map<String, dynamic> adherence,
    required UserSettings settings,
  }) async {
    final pdf = pw.Document();
    final now = DateTime.now();
    final dateStr = DateFormat('yyyy-MM-dd HH:mm').format(now);

    final score = adherence['score'] ?? 94;
    final taken = adherence['taken'] ?? 0;
    final snoozed = adherence['snoozed'] ?? 0;
    final skipped = adherence['skipped'] ?? 0;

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
                    style: pw.TextStyle(
                      font: pw.Font.helveticaBold(),
                      fontSize: 14,
                      color: PdfColors.blueGrey900,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Confidential Patient Medication & Hydration Report',
                    style: pw.TextStyle(
                      font: pw.Font.helvetica(),
                      fontSize: 10,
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
                    style: pw.TextStyle(
                      font: pw.Font.courier(),
                      fontSize: 9,
                      color: PdfColors.grey700,
                    ),
                  ),
                  pw.Text(
                    'Offline Vault · Pure Local Records',
                    style: pw.TextStyle(
                      font: pw.Font.helvetica(),
                      fontSize: 8.5,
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
              _buildMetricBox('ADHERENCE RATE', '$score%', 'Weekly Compliance', PdfColors.green800),
              pw.SizedBox(width: 8),
              _buildMetricBox('INTAKE RECORD', '$taken taken', '$snoozed snooze · $skipped skip', PdfColors.blueGrey800),
              pw.SizedBox(width: 8),
              _buildMetricBox('DAILY FLUID TARGET', '${settings.effectiveDailyTargetMl} ml', settings.customTargetWaterMl != null ? 'Custom Override' : '${settings.bodyWeightKg.round()}kg · ${settings.calorieTarget} kcal', PdfColors.teal800),
              pw.SizedBox(width: 8),
              _buildMetricBox('ACTIVE DRUGS', '${medicines.where((m) => m.isActive).length}', '${medicines.where((m) => m.isCritical).length} life-critical', PdfColors.indigo800),
            ],
          ),
          pw.SizedBox(height: 16),

          // 3. Active Medication Prescriptions Table
          pw.Text(
            'ACTIVE PRESCRIPTION SCHEDULE',
            style: pw.TextStyle(font: pw.Font.helveticaBold(), fontSize: 11, color: PdfColors.blueGrey900),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['MEDICINE', 'DOSAGE & UNIT', 'SCHEDULE', 'RELATION', 'STATUS', 'STOCK'],
            headerStyle: pw.TextStyle(font: pw.Font.helveticaBold(), fontSize: 8.5, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
            cellStyle: pw.TextStyle(font: pw.Font.helvetica(), fontSize: 8),
            cellAlignment: pw.Alignment.centerLeft,
            data: medicines.map((m) {
              final statusText = m.isCritical ? 'CRITICAL' : (m.isActive ? 'ACTIVE' : 'PAUSED');
              return [
                m.name.toUpperCase(),
                '${m.dosage} ${m.unit} (${m.format})',
                '${m.scheduledTime} · ${m.frequency}',
                m.foodTiming,
                statusText,
                '${m.currentStock} left (${m.estimatedDaysLeft}d)',
              ];
            }).toList(),
          ),
          pw.SizedBox(height: 16),

          // 4. Recent Intake Logs Table (last 20 logs)
          pw.Text(
            'RECENT DOSE VERIFICATION LOGS',
            style: pw.TextStyle(font: pw.Font.helveticaBold(), fontSize: 11, color: PdfColors.blueGrey900),
          ),
          pw.SizedBox(height: 6),
          if (doseLogs.isEmpty)
            pw.Text('No recent dose events logged.', style: pw.TextStyle(font: pw.Font.helvetica(), fontSize: 9, color: PdfColors.grey700))
          else
            pw.TableHelper.fromTextArray(
              headers: ['LOGGED TIME', 'MEDICATION', 'DOSE', 'ACTION', 'NOTES'],
              headerStyle: pw.TextStyle(font: pw.Font.helveticaBold(), fontSize: 8.5, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.grey800),
              cellStyle: pw.TextStyle(font: pw.Font.helvetica(), fontSize: 8),
              data: doseLogs.take(20).map((l) {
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

          // 5. Clinical Disclaimer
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
              style: pw.TextStyle(font: pw.Font.helvetica(), fontSize: 7.5, color: PdfColors.grey700),
            ),
          ),
        ],
      ),
    );

    return pdf;
  }

  pw.Widget _buildMetricBox(String label, String value, String subtext, PdfColor accent) {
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
            pw.Text(label, style: pw.TextStyle(font: pw.Font.helveticaBold(), fontSize: 7.5, color: accent)),
            pw.SizedBox(height: 2),
            pw.Text(value, style: pw.TextStyle(font: pw.Font.helveticaBold(), fontSize: 13, color: PdfColors.black)),
            pw.SizedBox(height: 2),
            pw.Text(subtext, style: pw.TextStyle(font: pw.Font.helvetica(), fontSize: 7.5, color: PdfColors.grey600)),
          ],
        ),
      ),
    );
  }
}
