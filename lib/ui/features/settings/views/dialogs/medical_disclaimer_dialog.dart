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
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.alertRedMuted,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'not medical advice: jal-aushadhi is a personal adherence companion and logging tool with optional partner mode. it does not provide medical diagnoses, treatment, clinical prescriptions, or continuous medical monitoring.',
                style: AppTypography.bodySmall.copyWith(
                  fontSize: 12.5,
                  color: colors.alertRed,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                ),
              ),
            ),
            const SizedBox(height: 14),
            const ClinicalDialogParagraph(
              title: '1. consult your physician',
              body:
                  'never adjust your medication dosage, schedule, or prescription regimen without consulting a licensed physician or pharmacist. always adhere to your doctor’s prescribed instructions.',
            ),
            const ClinicalDialogParagraph(
              title: '2. medical emergencies',
              body:
                  'do not use this app in medical emergencies. if you suspect an adverse reaction, drug toxicity, or life-threatening situation, call your local emergency service (112 / 911 / 999) or visit the nearest emergency room immediately.',
            ),
            const ClinicalDialogParagraph(
              title: '3. reliability & user responsibility',
              body:
                  'you are responsible for entering accurate dosage and timing data. while alarms utilize high-priority exact alarm scheduling, device oem battery managers or dead batteries can delay alarms. do not rely solely on this app for life-critical medications.',
            ),
            const ClinicalDialogParagraph(
              title: '4. partner mode & remote edits',
              body:
                  'partner alerts (missed dose, hydration deficit, low stock, nudges) are best-effort notifications over the internet and push networks, never a guaranteed medical monitoring service. network outages, os battery savers, or revoked tokens can delay or drop alerts. only grant medicine or water-schedule management permissions to people you fully trust, and verify every proposed or applied change against your physician’s prescription.',
            ),
            const ClinicalDialogParagraph(
              title: '5. limitation of liability',
              body:
                  'under no circumstances shall the developers be liable for any missed doses, medication errors, delayed partner alerts, adverse health events, or damages arising from the use of this software.',
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.slateBlue,
              foregroundColor: colors.onPrimary,
            ),
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'i understand',
              style: AppTypography.sans(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: colors.onPrimary,
              ),
            ),
          ),
        ],
      );
    },
  );
}
