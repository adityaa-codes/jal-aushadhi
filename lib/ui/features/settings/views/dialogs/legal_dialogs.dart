import 'package:material_ui/material_ui.dart';
import '../../../../../core/constants/app_metadata.dart';
import '../../../../core/theme/app_colors.dart';

export 'battery_optimization_dialog.dart';
export 'developer_contact_dialog.dart';
export 'medical_disclaimer_dialog.dart';
export 'privacy_policy_dialog.dart';

/// Opens the Flutter license attribution page for Jal-Aushadhi.
void showSettingsLicensesPage(BuildContext context) {
  final colors = AppColors.of(context);
  showLicensePage(
    context: context,
    applicationName: AppMetadata.appName,
    applicationVersion: AppMetadata.versionWithBuild,
    applicationIcon: Container(
      width: 48,
      height: 48,
      margin: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Icon(Icons.shield_outlined, size: 28, color: colors.slateBlue),
    ),
    applicationLegalese:
        '© 2026 ${AppMetadata.maintainerName}. Built with 100% offline-first principles. Released under MIT License.',
  );
}
