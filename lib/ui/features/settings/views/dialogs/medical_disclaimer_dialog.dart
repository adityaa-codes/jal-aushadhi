import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import 'clinical_dialog_scaffold.dart';

/// Shows the clinical and regulatory medical disclaimer dialog.
void showMedicalDisclaimerDialog(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (ctx) {
      final colors = AppColors.of(ctx);
      return ClinicalDialogScaffold(
        icon: Icons.medical_services_outlined,
        iconColor: colors.alertRed,
        iconBackgroundColor: colors.alertRedMuted,
        title: 'medical disclaimer',
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.alertRedMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: colors.alertRed.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                'NOT MEDICAL ADVICE: Jal-Aushadhi is a personal adherence companion and logging tool (with optional Partner Mode). It does not provide medical diagnoses, treatment, clinical prescriptions, or continuous medical monitoring.',
                style: AppTypography.mono(
                  fontSize: 12.5,
                  color: colors.alertRed,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 14),
            const ClinicalDialogParagraph(
              title: '1. CONSULT YOUR PHYSICIAN',
              body:
                  'Never adjust your medication dosage, schedule, or prescription regimen without consulting a licensed physician or pharmacist. Always adhere to your doctor’s prescribed instructions.',
            ),
            const ClinicalDialogParagraph(
              title: '2. MEDICAL EMERGENCIES',
              body:
                  'Do NOT use this app in medical emergencies. If you suspect an adverse reaction, drug toxicity, or life-threatening situation, call your local emergency service (112 / 911 / 999) or visit the nearest emergency room immediately.',
            ),
            const ClinicalDialogParagraph(
              title: '3. RELIABILITY & USER RESPONSIBILITY',
              body:
                  'You are responsible for entering accurate dosage and timing data. While alarms utilize high-priority exact alarm scheduling, device OEM battery managers or dead batteries can delay alarms. Do not rely solely on this app for life-critical medications.',
            ),
            const ClinicalDialogParagraph(
              title: '4. PARTNER MODE & REMOTE EDITS',
              body:
                  'Partner alerts (missed dose, hydration deficit, low stock, nudges) are best-effort notifications over the internet and push networks, never a guaranteed medical monitoring service. Network outages, OS battery savers, or revoked tokens can delay or drop alerts. Only grant medicine or water-schedule management permissions to people you fully trust, and verify every proposed or applied change against your physician’s prescription.',
            ),
            const ClinicalDialogParagraph(
              title: '5. LIMITATION OF LIABILITY',
              body:
                  'Under no circumstances shall the developers be liable for any missed doses, medication errors, delayed partner alerts, adverse health events, or damages arising from the use of this software.',
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.slateBlue,
              foregroundColor: colors.onPrimary,
              minimumSize: const Size(48, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'i understand',
              style: AppTypography.mono(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: colors.onPrimary,
              ),
            ),
          ),
        ],
      );
    },
  );
}
