import 'package:material_ui/material_ui.dart';
import '../../../../../core/constants/app_metadata.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/icon_tile_badge.dart';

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
    applicationIcon: Padding(
      padding: const EdgeInsets.all(8),
      child: IconTileBadge(
        icon: Icons.shield_outlined,
        color: colors.slateBlue,
        backgroundColor: colors.surfaceElevated,
        size: 48,
        iconSize: 26,
      ),
    ),
    applicationLegalese:
        '© 2026 ${AppMetadata.maintainerName}. Built with 100% offline-first principles. Released under MIT License.',
  );
}
