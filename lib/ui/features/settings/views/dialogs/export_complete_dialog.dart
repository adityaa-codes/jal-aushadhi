import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../../../../core/platform/runtime_platform.dart';
import '../../../../../data/services/backup_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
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
      icon: Icons.check_circle_outline,
      iconColor: colors.sage,
      iconBackgroundColor: colors.sageMuted,
      title: 'vault backup exported',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'verified offline snapshot ready to save. backup json is unencrypted plaintext, so store the saved file securely.',
            style: AppTypography.mono(
              fontSize: 13,
              color: colors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          _ExportDetailsCard(
            export: export,
            onCopyChecksum: () => _copyText(export.checksum, 'checksum copied'),
          ),
          if (_statusMessage != null) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: _statusIsError
                      ? colors.alertRed.withValues(alpha: 0.1)
                      : colors.sageMuted,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: _statusIsError ? colors.alertRed : colors.sage,
                  ),
                ),
                child: Text(
                  _statusMessage!,
                  style: AppTypography.mono(
                    fontSize: 11.5,
                    color: _statusIsError ? colors.alertRed : colors.sage,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
      actions: [
        OutlinedButton(
          style: outlinedFocusStyle(
            colors: colors,
            restBorderColor: colors.sage,
            foregroundColor: colors.sage,
            radius: 8,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
          onPressed: () async {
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
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.share, size: 16, color: colors.sage),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'share / save file',
                  style: AppTypography.mono(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.sage,
                  ),
                ),
              ),
            ],
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => _copyText(
            export.jsonString,
            'plaintext backup copied to clipboard',
          ),
          child: Text(
            'copy plaintext',
            style: AppTypography.mono(
              fontSize: 12.5,
              color: colors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.slateBlue,
            foregroundColor: colors.onPrimary,
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          onPressed: () => Navigator.pop(context),
          child: Text(
            'done',
            style: AppTypography.mono(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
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
      onTap: onCopyChecksum,
      borderRadius: BorderRadius.circular(4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.copy,
            size: 12,
            color: colors.textSecondary,
          ),
          const SizedBox(width: 4),
          Text(
            'copy',
            style: AppTypography.mono(
              fontSize: 11,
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
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(10),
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
                  style: AppTypography.mono(
                    fontSize: 12,
                    color: colors.textTertiary,
                  ),
                ),
                Text(
                  export.fileName,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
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
                  style: AppTypography.mono(
                    fontSize: 12,
                    color: colors.textTertiary,
                  ),
                ),
                Text(
                  '${(export.byteLength / 1024).toStringAsFixed(1)} kb (${export.byteLength} b)',
                  style: AppTypography.mono(
                    fontSize: 13,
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
                  style: AppTypography.mono(
                    fontSize: 12,
                    color: colors.textTertiary,
                  ),
                ),
                Text(
                  '${export.medicineCount} meds · ${export.doseLogCount} doses · ${export.waterLogCount} water',
                  style: AppTypography.mono(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Divider(height: 12),
          const SizedBox(height: 4),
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
                    'sha-256:',
                    style: AppTypography.mono(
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
                fontSize: 12,
                color: colors.slateBlue,
              ),
            ),
          ] else
            Row(
              children: [
                Text(
                  'sha-256: ',
                  style: AppTypography.mono(
                    fontSize: 12,
                    color: colors.textTertiary,
                  ),
                ),
                Expanded(
                  child: Text(
                    export.checksum,
                    style: AppTypography.mono(
                      fontSize: 12,
                      color: colors.slateBlue,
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
