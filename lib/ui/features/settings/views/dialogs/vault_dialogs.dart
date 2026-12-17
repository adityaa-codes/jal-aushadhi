import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../../data/services/backup_service.dart';
import '../../../../../data/services/biometric_service.dart';
import '../../../../../data/services/vibration_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/tactile_pressable.dart';
import '../../view_models/settings_view_model.dart';

/// Displays verified vault export metadata, checksum copy, and native file save action.
void showExportCompleteDialog(BuildContext context, VaultExportDetails export) {
  showDialog<void>(
    context: context,
    builder: (ctx) {
      final colors = AppColors.of(ctx);
      return AlertDialog(
        backgroundColor: colors.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.border, width: 1.2),
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.sageMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.sage.withValues(alpha: 0.3)),
              ),
              child: Icon(Icons.check_circle_outline, size: 22, color: colors.sage),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'vault backup exported',
                style: AppTypography.headlineSmall.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'verified offline snapshot generated & copied to clipboard.',
                style: AppTypography.mono(
                  fontSize: 13,
                  color: colors.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  border: Border.all(color: colors.border),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'file',
                          style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            export.fileName,
                            textAlign: TextAlign.right,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.mono(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          'size',
                          style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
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
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          'records',
                          style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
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
                    const SizedBox(height: 10),
                    const Divider(height: 12),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          'sha-256: ',
                          style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
                        ),
                        Expanded(
                          child: Text(
                            export.checksum,
                            style: AppTypography.mono(fontSize: 12, color: colors.slateBlue),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Semantics(
                          button: true,
                          label: 'Copy SHA-256 checksum',
                          excludeSemantics: true,
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                Clipboard.setData(ClipboardData(text: export.checksum));
                                if (ctx.mounted) {
                                  AppFeedback.showToast(ctx, 'checksum copied');
                                }
                              },
                              borderRadius: BorderRadius.circular(4),
                              focusColor: colors.borderFocused.withValues(alpha: 0.25),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                                child: Center(
                                  widthFactor: 1,
                                  child: Ink(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: colors.surface,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: colors.border),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.copy, size: 12, color: colors.textSecondary),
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
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: colors.sage),
              foregroundColor: colors.sage,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            onPressed: () async {
              try {
                final savedUri = await FilePicker.saveFile(
                  fileName: export.fileName,
                  bytes: Uint8List.fromList(utf8.encode(export.jsonString)),
                  mimeType: 'application/json',
                  dialogTitle: 'Save vault backup',
                );
                if (savedUri != null && ctx.mounted) {
                  AppFeedback.showToast(ctx, 'saved ${export.fileName}');
                }
              } catch (e) {
                if (ctx.mounted) {
                  AppFeedback.showToast(ctx, 'save error: $e');
                }
              }
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.share, size: 16, color: colors.sage),
                const SizedBox(width: 6),
                Text(
                  'share / save file',
                  style: AppTypography.mono(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.sage,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.slateBlue,
              foregroundColor: colors.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            onPressed: () => Navigator.pop(ctx),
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
    },
  );
}

/// Opens the backup JSON restore dialog and passes a non-empty payload to [onVerifiedPayload].
void showRestoreBackupDialog(
  BuildContext context, {
  required VibrationService vibrationService,
  required ValueChanged<String> onVerifiedPayload,
}) {
  showDialog<void>(
    context: context,
    builder: (ctx) => _RestoreBackupDialog(
      vibrationService: vibrationService,
      onVerifiedPayload: onVerifiedPayload,
    ),
  );
}

class _RestoreBackupDialog extends StatefulWidget {
  final VibrationService vibrationService;
  final ValueChanged<String> onVerifiedPayload;

  const _RestoreBackupDialog({
    required this.vibrationService,
    required this.onVerifiedPayload,
  });

  @override
  State<_RestoreBackupDialog> createState() => _RestoreBackupDialogState();
}

class _RestoreBackupDialogState extends State<_RestoreBackupDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _loadedFileName;
  int? _loadedFileSizeBytes;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _formatRestoreFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    return '${(bytes / 1024).round()} KB';
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return AlertDialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.border, width: 1.2),
        borderRadius: BorderRadius.circular(16),
      ),
      title: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colors.alertRedMuted,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colors.alertRed.withValues(alpha: 0.3)),
            ),
            child: Icon(Icons.settings_backup_restore, size: 20, color: colors.alertRed),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'restore vault backup',
              style: AppTypography.headlineSmall.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.alertRedMuted.withValues(alpha: 0.25),
                border: Border.all(color: colors.alertRed.withValues(alpha: 0.4)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.warning_amber_rounded, size: 18, color: colors.alertRed),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'restoring will overwrite current vault data with verified backup records.',
                      style: AppTypography.mono(
                        fontSize: 12.5,
                        color: colors.textPrimary,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'backup payload (json)',
              style: AppTypography.mono(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                TactilePressable(
                  onTap: () async {
                    try {
                      final files = await FilePicker.pickFiles(
                        type: FileType.custom,
                        allowedExtensions: ['json'],
                      );
                      if (files.isNotEmpty) {
                        final pickedFile = files.single;
                        final bytes = await pickedFile.readAsBytes();
                        final content = utf8.decode(bytes);
                        if (!context.mounted) return;
                        if (content.trim().isNotEmpty) {
                          setState(() {
                            _controller.text = content.trim();
                            _loadedFileName = pickedFile.name;
                            _loadedFileSizeBytes = bytes.length;
                          });
                          unawaited(widget.vibrationService.tap());
                          AppFeedback.showToast(context, '✓ loaded: ${pickedFile.name}');
                        } else {
                          AppFeedback.showToast(context, 'selected file is empty');
                        }
                      }
                    } catch (e) {
                      if (context.mounted) {
                        AppFeedback.showToast(context, 'failed to read file: $e');
                      }
                    }
                  },
                  semanticLabel: 'Pick backup JSON file',
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      border: Border.all(color: colors.border),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.folder_open, size: 14, color: colors.slateBlue),
                        const SizedBox(width: 5),
                        Text(
                          'pick file',
                          style: AppTypography.mono(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colors.slateBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                TactilePressable(
                  semanticLabel: 'Paste backup JSON from clipboard',
                  onTap: () async {
                    final data = await Clipboard.getData('text/plain');
                    if (!context.mounted) return;
                    if (data?.text != null && data!.text!.trim().isNotEmpty) {
                      setState(() {
                        _controller.text = data.text!.trim();
                        _loadedFileName = null;
                        _loadedFileSizeBytes = null;
                      });
                      unawaited(widget.vibrationService.tap());
                      AppFeedback.showToast(context, '✓ pasted from clipboard');
                    } else {
                      AppFeedback.showToast(context, 'clipboard is empty');
                    }
                  },
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      border: Border.all(color: colors.border),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.content_paste, size: 14, color: colors.sage),
                        const SizedBox(width: 5),
                        Text(
                          'paste from clipboard',
                          style: AppTypography.mono(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colors.sage,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (_loadedFileName != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: colors.sageMuted.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: colors.sage.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.check_circle_outline, size: 14, color: colors.sage),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'loaded from: $_loadedFileName${_loadedFileSizeBytes != null ? ' (${_formatRestoreFileSize(_loadedFileSizeBytes!)})' : ''}',
                        style: AppTypography.mono(fontSize: 11.5, color: colors.textPrimary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Clear loaded file',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      onPressed: () {
                        setState(() {
                          _loadedFileName = null;
                          _loadedFileSizeBytes = null;
                          _controller.clear();
                        });
                      },
                      icon: Icon(Icons.close, size: 16, color: colors.textTertiary),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _controller,
              maxLines: 5,
              style: AppTypography.mono(fontSize: 13, color: colors.textPrimary),
              decoration: InputDecoration(
                hintText: 'paste exported json backup envelope here...',
                hintStyle: AppTypography.mono(fontSize: 13, color: colors.textTertiary),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: colors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: colors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: colors.slateBlue, width: 1.5),
                ),
                contentPadding: const EdgeInsets.all(12),
              ),
              onChanged: (text) {
                if (_loadedFileName != null && text.trim().isEmpty) {
                  setState(() {
                    _loadedFileName = null;
                    _loadedFileSizeBytes = null;
                  });
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'cancel',
            style: AppTypography.mono(fontSize: 13, color: colors.textSecondary),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.slateBlue,
            foregroundColor: colors.onPrimary,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          ),
          onPressed: () {
            final payload = _controller.text.trim();
            if (payload.isEmpty) {
              AppFeedback.showToast(context, 'please provide backup payload');
              return;
            }
            Navigator.pop(context);
            widget.onVerifiedPayload(payload);
          },
          child: Text(
            'verify & restore',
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

/// Shows confirmation dialog before wiping all vault records and returning to onboarding.
void showConfirmClearDialog(
  BuildContext context, {
  required SettingsViewModel viewModel,
  required BiometricService biometricService,
  required VoidCallback onCleared,
}) {
  showDialog<void>(
    context: context,
    builder: (ctx) {
      final colors = AppColors.of(ctx);
      return AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.border, width: 1.2),
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.alertRedMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.alertRed.withValues(alpha: 0.3)),
              ),
              child: Icon(Icons.delete_forever_outlined, size: 20, color: colors.alertRed),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'clear all data',
                style: AppTypography.headlineSmall.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'permanently wipes all medicine prescriptions, intake logs, and settings, returning to initial setup. are you sure?',
          style: AppTypography.bodySmall.copyWith(
            fontSize: 13.5,
            height: 1.45,
            color: colors.textPrimary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'cancel',
              style: AppTypography.mono(fontSize: 13, color: colors.textSecondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.alertRed,
              foregroundColor: colors.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            ),
            onPressed: () async {
              if (viewModel.settings.biometricLockEnabled) {
                final authRes = await biometricService.authenticateWithStatus(
                  reason: 'confirm wiping all vault data',
                );
                if (!authRes.success) {
                  if (ctx.mounted) {
                    AppFeedback.showToast(
                      ctx,
                      authRes.message ?? 'biometric confirmation required to wipe data',
                    );
                  }
                  return;
                }
              }
              await viewModel.clearAllData();
              if (ctx.mounted) Navigator.pop(ctx);
              onCleared();
            },
            child: Text(
              'clear everything',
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
