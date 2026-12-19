import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../view_models/settings_view_model.dart';
import 'clinical_dialog_scaffold.dart';

/// Opens the backup JSON restore dialog and passes a non-empty payload to [onVerifiedPayload].
void showRestoreBackupDialog(
  BuildContext context, {
  required SettingsViewModel viewModel,
  required ValueChanged<String> onVerifiedPayload,
}) {
  showDialog<void>(
    context: context,
    builder: (ctx) => _RestoreBackupDialog(
      viewModel: viewModel,
      onVerifiedPayload: onVerifiedPayload,
    ),
  );
}

class _RestoreBackupDialog extends StatefulWidget {
  final SettingsViewModel viewModel;
  final ValueChanged<String> onVerifiedPayload;

  const _RestoreBackupDialog({
    required this.viewModel,
    required this.onVerifiedPayload,
  });

  @override
  State<_RestoreBackupDialog> createState() => _RestoreBackupDialogState();
}

class _RestoreBackupDialogState extends State<_RestoreBackupDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _loadedFileName;
  int? _loadedFileSizeBytes;
  String? _inlineFeedback;
  bool _inlineIsError = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _formatRestoreFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    return '${(bytes / 1024).round()} KB';
  }

  Future<void> _pickFile() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (files.isEmpty) return;
      final pickedFile = files.single;
      final bytes = await pickedFile.readAsBytes();
      final content = utf8.decode(bytes);
      if (!mounted) return;
      if (content.trim().isNotEmpty) {
        widget.viewModel.playTapHaptic();
        setState(() {
          _controller.text = content.trim();
          _loadedFileName = pickedFile.name;
          _loadedFileSizeBytes = bytes.length;
          _inlineFeedback = '✓ loaded: ${pickedFile.name}';
          _inlineIsError = false;
        });
      } else {
        setState(() {
          _inlineFeedback = 'selected file is empty';
          _inlineIsError = true;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _inlineFeedback = 'failed to read file: $e';
        _inlineIsError = true;
      });
    }
  }

  Future<void> _pasteClipboard() async {
    final result = await widget.viewModel.readClipboardText();
    if (!mounted) return;
    if (result.error != null) {
      setState(() {
        _inlineFeedback = 'clipboard error: ${result.error}';
        _inlineIsError = true;
      });
      return;
    }
    if (result.text != null && result.text!.trim().isNotEmpty) {
      widget.viewModel.playTapHaptic();
      setState(() {
        _controller.text = result.text!.trim();
        _loadedFileName = null;
        _loadedFileSizeBytes = null;
        _inlineFeedback = '✓ pasted from clipboard';
        _inlineIsError = false;
      });
    } else {
      setState(() {
        _inlineFeedback = 'clipboard is empty';
        _inlineIsError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ClinicalDialogScaffold(
      icon: Icons.settings_backup_restore,
      iconColor: colors.alertRed,
      iconBackgroundColor: colors.alertRedMuted,
      title: 'restore vault backup',
      content: Column(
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
                Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: colors.alertRed,
                ),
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
              FocusableSurface(
                onTap: _pickFile,
                semanticLabel: 'Pick backup JSON file',
                borderRadius: BorderRadius.circular(6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  border: Border.all(color: colors.border),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.folder_open,
                      size: 14,
                      color: colors.slateBlue,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        'pick file',
                        style: AppTypography.mono(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.slateBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              FocusableSurface(
                semanticLabel: 'Paste backup JSON from clipboard',
                onTap: _pasteClipboard,
                borderRadius: BorderRadius.circular(6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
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
                    Flexible(
                      child: Text(
                        'paste from clipboard',
                        style: AppTypography.mono(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.sage,
                        ),
                      ),
                    ),
                  ],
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
                  Icon(
                    Icons.check_circle_outline,
                    size: 14,
                    color: colors.sage,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'loaded from: $_loadedFileName${_loadedFileSizeBytes != null ? ' (${_formatRestoreFileSize(_loadedFileSizeBytes!)})' : ''}',
                      style: AppTypography.mono(
                        fontSize: 11.5,
                        color: colors.textPrimary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'Clear loaded file',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: () {
                      setState(() {
                        _loadedFileName = null;
                        _loadedFileSizeBytes = null;
                        _controller.clear();
                      });
                    },
                    icon: Icon(
                      Icons.close,
                      size: 16,
                      color: colors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_inlineFeedback != null) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                _inlineFeedback!,
                style: AppTypography.mono(
                  fontSize: 11.5,
                  color: _inlineIsError ? colors.alertRed : colors.sage,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _controller,
            maxLines: 5,
            style: AppTypography.mono(fontSize: 13, color: colors.textPrimary),
            decoration: InputDecoration(
              labelText: 'json backup envelope',
              hintText: 'paste exported json backup envelope here...',
              hintStyle: AppTypography.mono(
                fontSize: 13,
                color: colors.textTertiary,
              ),
              contentPadding: const EdgeInsets.all(12),
            ),
            onChanged: (text) {
              if (_inlineFeedback != null) {
                setState(() => _inlineFeedback = null);
              }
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
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => Navigator.pop(context),
          child: Text(
            'cancel',
            style: AppTypography.mono(
              fontSize: 13,
              color: colors.textSecondary,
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
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          ),
          onPressed: () {
            final payload = _controller.text.trim();
            if (payload.isEmpty) {
              setState(() {
                _inlineFeedback = 'please provide backup payload';
                _inlineIsError = true;
              });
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
