import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';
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
    if (bytes < 1024) return '$bytes b';
    return '${(bytes / 1024).round()} kb';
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
          _inlineFeedback = 'loaded ${pickedFile.name}';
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
        _inlineFeedback = 'pasted from clipboard';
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
      icon: Icons.settings_backup_restore_rounded,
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
              color: colors.alertRedMuted,
              borderRadius: BorderRadius.circular(14),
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
                    'restoring replaces current vault data with records from your backup.',
                    style: AppTypography.bodySmall.copyWith(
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
            'backup payload',
            style: AppTypography.sans(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 2,
            children: [
              CompactChip(
                label: 'pick file',
                icon: Icons.folder_open_rounded,
                semanticLabel: 'Pick backup JSON file',
                isSelected: true,
                selectedColor: colors.slateBlue,
                onTap: _pickFile,
              ),
              CompactChip(
                label: 'paste from clipboard',
                icon: Icons.content_paste_rounded,
                semanticLabel: 'Paste backup JSON from clipboard',
                isSelected: true,
                selectedColor: colors.sage,
                onTap: _pasteClipboard,
              ),
            ],
          ),
          if (_loadedFileName != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: colors.sageMuted,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.check_circle_outline_rounded,
                    size: 16,
                    color: colors.sage,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$_loadedFileName${_loadedFileSizeBytes != null ? ' · ${_formatRestoreFileSize(_loadedFileSizeBytes!)}' : ''}',
                      style: AppTypography.mono(
                        fontSize: 11.5,
                        color: colors.textPrimary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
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
                      Icons.close_rounded,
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
                _inlineFeedback!.toLowerCase(),
                style: AppTypography.sans(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: _inlineIsError ? colors.alertRed : colors.sage,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _controller,
            maxLines: 5,
            style: AppTypography.mono(fontSize: 12.5, color: colors.textPrimary),
            decoration: const InputDecoration(
              labelText: 'json backup',
              alignLabelWithHint: true,
              hintText: 'paste exported json backup here...',
              contentPadding: EdgeInsets.all(12),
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
          onPressed: () => Navigator.pop(context),
          child: Text(
            'cancel',
            style: AppTypography.sans(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: colors.textSecondary,
            ),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.slateBlue,
            foregroundColor: colors.onPrimary,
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
