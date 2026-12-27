import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../../../../data/services/backup_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/icon_tile_badge.dart';
import '../../view_models/settings_view_model.dart';

/// Multi-step progress modal displaying backup verification and SQLite restore state.
class RestoreProgressModal extends StatefulWidget {
  final SettingsViewModel viewModel;
  final String payload;
  final FutureOr<void> Function() onVaultRestored;

  const RestoreProgressModal({
    super.key,
    required this.viewModel,
    required this.payload,
    required this.onVaultRestored,
  });

  @override
  State<RestoreProgressModal> createState() => _RestoreProgressModalState();
}

class _RestoreProgressModalState extends State<RestoreProgressModal> {
  double _progress = 0.05;
  String _currentStep = 'initializing restore pipeline...';
  BackupResult? _result;
  bool _isDone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _executeRestore();
    });
  }

  Future<void> _executeRestore() async {
    BackupResult outcome;
    try {
      outcome = await widget.viewModel.restoreBackup(
        widget.payload,
        onProgress: (step, prog) {
          if (mounted) {
            setState(() {
              _currentStep = step;
              _progress = prog;
            });
          }
        },
      );

      if (outcome.success) {
        await Future<void>.value(widget.onVaultRestored());
      }
    } catch (e) {
      outcome = BackupResult(
        success: false,
        message: 'restore interrupted: $e',
      );
    }

    if (!mounted) return;
    setState(() {
      _result = outcome;
      _isDone = true;
      _progress = outcome.success ? 1.0 : _progress;
      _currentStep = outcome.success
          ? 'vault restore completed'
          : 'restore failed';
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isSuccess = _result?.success ?? false;
    final stateColor = !_isDone
        ? colors.slateBlue
        : (isSuccess ? colors.sage : colors.alertRed);
    final stateBg = !_isDone
        ? colors.slateBlueMuted
        : (isSuccess ? colors.sageMuted : colors.alertRedMuted);

    return PopScope(
      canPop: _isDone,
      child: AlertDialog(
        backgroundColor: colors.surface,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Row(
          children: [
            IconTileBadge(
              icon: !_isDone
                  ? Icons.hourglass_top_rounded
                  : (isSuccess
                      ? Icons.check_circle_outline_rounded
                      : Icons.error_outline_rounded),
              color: stateColor,
              backgroundColor: stateBg,
              size: 38,
              iconSize: 19,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  !_isDone
                      ? 'restoring vault...'
                      : (isSuccess ? 'restore completed' : 'restore failed'),
                  style: AppTypography.headlineSmall.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: _progress,
                    minHeight: 8,
                    semanticsLabel: 'Vault backup restoration progress',
                    semanticsValue: '${(_progress * 100).toInt()}%',
                    backgroundColor: colors.surfaceElevated,
                    valueColor: AlwaysStoppedAnimation<Color>(stateColor),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          _currentStep.toLowerCase(),
                          style: AppTypography.sans(
                            fontSize: 12.5,
                            color: colors.textSecondary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${(_progress * 100).toInt()}%',
                      style: AppTypography.mono(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: stateColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      _buildStepRow(
                        colors,
                        '1. envelope & format check',
                        _progress >= 0.15,
                      ),
                      const SizedBox(height: 8),
                      _buildStepRow(
                        colors,
                        '2. sha-256 integrity check',
                        _progress >= 0.55,
                      ),
                      const SizedBox(height: 8),
                      _buildStepRow(
                        colors,
                        '3. atomic database write',
                        _progress >= 0.85,
                      ),
                      const SizedBox(height: 8),
                      _buildStepRow(
                        colors,
                        '4. state reload & alarm sync',
                        _progress >= 1.0,
                      ),
                    ],
                  ),
                ),
                if (_isDone && isSuccess && _result != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.sageMuted,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'summary of restored vault:',
                          style: AppTypography.sans(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: colors.sage,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${_result!.medicineCount} medications restored\n'
                          '${_result!.doseLogCount} dose log entries restored\n'
                          '${_result!.waterLogCount} water logs restored\n'
                          'alarms & reminders synchronized',
                          style: AppTypography.bodySmall.copyWith(
                            fontSize: 12.5,
                            height: 1.45,
                            color: colors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_isDone && !isSuccess && _result != null) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.alertRedMuted,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        'error: ${_result!.message}'.toLowerCase(),
                        style: AppTypography.bodySmall.copyWith(
                          fontSize: 12.5,
                          color: colors.alertRed,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          if (_isDone)
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: isSuccess ? colors.sage : colors.alertRed,
                foregroundColor: colors.onPrimary,
              ),
              onPressed: () => Navigator.pop(context),
              child: Text(
                isSuccess ? 'done' : 'close',
                style: AppTypography.sans(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: colors.onPrimary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStepRow(AppColorTokens colors, String title, bool isDone) {
    return Semantics(
      label: '$title: ${isDone ? "completed" : "pending"}',
      excludeSemantics: true,
      child: Row(
        children: [
          Icon(
            isDone ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
            size: 16,
            color: isDone ? colors.sage : colors.textTertiary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: AppTypography.sans(
                fontSize: 12.5,
                color: isDone ? colors.textPrimary : colors.textTertiary,
                fontWeight: isDone ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
