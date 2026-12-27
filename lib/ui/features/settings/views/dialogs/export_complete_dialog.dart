import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../../core/platform/runtime_platform.dart';
import '../../../../../data/services/backup_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../view_models/settings_view_model.dart';
import 'clinical_dialog_scaffold.dart';

/// Writes [export] JSON through the native save dialog and ensures desktop file flush.
Future<Uri?> saveVaultBackupFile(
  VaultExportDetails export, {
  Future<Uri?> Function({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required String dialogTitle,
  })? pickSaveUri,
}) async {
  final bytes = Uint8List.fromList(utf8.encode(export.jsonString));
  final picker = pickSaveUri ??
      ({
        required String fileName,
        required Uint8List bytes,
        required String mimeType,
        required String dialogTitle,
      }) =>
          FilePicker.saveFile(
            fileName: fileName,
            bytes: bytes,
            mimeType: mimeType,
            dialogTitle: dialogTitle,
          );
  final savedUri = await picker(
    fileName: export.fileName,
    bytes: bytes,
    mimeType: 'application/json',
    dialogTitle: 'Save vault backup',
  );
  if (savedUri != null) {
    await RuntimePlatform.writeBytesToFileUriIfDesktop(savedUri, bytes);
  }
  return savedUri;
}

/// Displays verified vault export metadata, checksum copy, and native file save action.
void showExportCompleteDialog(
  BuildContext context,
  VaultExportDetails export, {
  required SettingsViewModel viewModel,
}) {
  showDialog<void>(
    context: context,
    builder: (ctx) => _ExportCompleteDialog(export: export, viewModel: viewModel),
  );
}

class _ExportCompleteDialog extends StatefulWidget {
  final VaultExportDetails export;
  final SettingsViewModel viewModel;

  const _ExportCompleteDialog({
    required this.export,
    required this.viewModel,
  });

  @override
  State<_ExportCompleteDialog> createState() => _ExportCompleteDialogState();
}

class _ExportCompleteDialogState extends State<_ExportCompleteDialog> {
  String? _statusMessage;
  bool _statusIsError = false;

  void _setStatus(String message, {bool isError = false}) {
    if (!mounted) return;
    setState(() {
      _statusMessage = message;
      _statusIsError = isError;
    });
  }

  Future<void> _copyText(String value, String successMessage) async {
    final err = await widget.viewModel.copyToClipboard(value);
    if (err == null) {
      _setStatus(successMessage);
    } else {
      _setStatus('clipboard error: $err', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final export = widget.export;

    return ClinicalDialogScaffold(
      icon: Icons.check_circle_outline_rounded,
      iconColor: colors.sage,
      iconBackgroundColor: colors.sageMuted,
      title: 'vault backup exported',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'offline snapshot ready to save. backup json is unencrypted plaintext, so keep the saved file somewhere safe.',
            style: AppTypography.bodySmall.copyWith(
              fontSize: 13,
              color: colors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          _ExportDetailsCard(
            export: export,
            onCopyChecksum: () => _copyText(export.checksum, 'checksum copied'),
          ),
          const SizedBox(height: 12),
          FocusableSurface(
            shrinkWrap: false,
            semanticLabel: 'Share or save backup file',
            haptic: SurfaceHaptic.selection,
            borderRadius: BorderRadius.circular(12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: colors.sageMuted,
              borderRadius: BorderRadius.circular(12),
            ),
            onTap: () async {
              try {
                final savedUri = await saveVaultBackupFile(export);
                if (savedUri != null) {
                  _setStatus('saved ${export.fileName}');
                }
              } catch (e) {
                _setStatus('save error: $e', isError: true);
              }
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.share_rounded, size: 16, color: colors.sage),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'share / save file',
                    style: AppTypography.sans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: colors.sage,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_statusMessage != null) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: _statusIsError
                      ? colors.alertRedMuted
                      : colors.sageMuted,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _statusMessage!.toLowerCase(),
                  style: AppTypography.sans(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _statusIsError ? colors.alertRed : colors.sage,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => _copyText(
            export.jsonString,
            'plaintext backup copied to clipboard',
          ),
          child: Text(
            'copy plaintext',
            style: AppTypography.sans(
              fontSize: 13,
              color: colors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.slateBlue,
            foregroundColor: colors.onPrimary,
          ),
          onPressed: () => Navigator.pop(context),
          child: Text(
            'done',
            style: AppTypography.sans(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: colors.onPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _ExportDetailsCard extends StatelessWidget {
  final VaultExportDetails export;
  final VoidCallback onCopyChecksum;

  const _ExportDetailsCard({
    required this.export,
    required this.onCopyChecksum,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final stackChecksum =
        MediaQuery.textScalerOf(context).scale(1.0) > 1.35 ||
        MediaQuery.sizeOf(context).width < 360;
    final copyButton = FocusableSurface(
      semanticLabel: 'Copy SHA-256 checksum',
      haptic: SurfaceHaptic.selection,
      onTap: onCopyChecksum,
      borderRadius: BorderRadius.circular(999),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.copy_rounded,
            size: 12,
            color: colors.textSecondary,
          ),
          const SizedBox(width: 4),
          Text(
            'copy',
            style: AppTypography.sans(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  'file',
                  style: AppTypography.sans(
                    fontSize: 12,
                    color: colors.textTertiary,
                  ),
                ),
                Text(
                  export.fileName,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  'size',
                  style: AppTypography.sans(
                    fontSize: 12,
                    color: colors.textTertiary,
                  ),
                ),
                Text(
                  '${(export.byteLength / 1024).toStringAsFixed(1)} kb · ${export.byteLength} b',
                  style: AppTypography.mono(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: colors.sage,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  'records',
                  style: AppTypography.sans(
                    fontSize: 12,
                    color: colors.textTertiary,
                  ),
                ),
                Text(
                  '${export.medicineCount} meds · ${export.doseLogCount} doses · ${export.waterLogCount} water',
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Divider(
            height: 1,
            color: colors.textPrimary.withValues(alpha: 0.08),
          ),
          const SizedBox(height: 10),
          if (stackChecksum) ...[
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Text(
                    'sha-256',
                    style: AppTypography.sans(
                      fontSize: 12,
                      color: colors.textTertiary,
                    ),
                  ),
                  copyButton,
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              export.checksum,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.mono(
                fontSize: 11.5,
                color: colors.slateBlueLight,
              ),
            ),
          ] else
            Row(
              children: [
                Text(
                  'sha-256  ',
                  style: AppTypography.sans(
                    fontSize: 12,
                    color: colors.textTertiary,
                  ),
                ),
                Expanded(
                  child: Text(
                    export.checksum,
                    style: AppTypography.mono(
                      fontSize: 11.5,
                      color: colors.slateBlueLight,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 6),
                copyButton,
              ],
            ),
        ],
      ),
    );
  }
}
