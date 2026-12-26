import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../data/services/partner/sync_engine.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../view_models/partner_view_model.dart';

enum _AuthMode { signIn, createAccount, resetPassword }

/// Email + password opt-in screen with one-time recovery code reset (no email OTP needed).
class PartnerAuthScreen extends StatefulWidget {
  final PartnerViewModel viewModel;

  const PartnerAuthScreen({
    super.key,
    required this.viewModel,
  });

  @override
  State<PartnerAuthScreen> createState() => _PartnerAuthScreenState();
}

class _PartnerAuthScreenState extends State<PartnerAuthScreen> {
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _recoveryCtrl = TextEditingController();

  _AuthMode _mode = _AuthMode.signIn;
  bool _obscurePassword = true;
  bool _uploadExistingLocal = true;
  String? _localValidationError;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _recoveryCtrl.dispose();
    super.dispose();
  }

  Future<bool?> _showMergeOrCloudOnlyDialog() {
    return showDialog<bool>(
      context: context,
      builder: (ctx) {
        final colors = AppColors.of(ctx);
        return AlertDialog(
          backgroundColor: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            'existing cloud account',
            style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
          ),
          content: Text(
            'this device has custom local rows. merge them into your cloud account or use cloud data only?',
            style: AppTypography.bodySmall.copyWith(color: colors.textSecondary, height: 1.45),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 42)),
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                'use cloud only',
                style: AppTypography.sans(color: colors.textPrimary),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.slateBlue,
                foregroundColor: colors.onPrimary,
                elevation: 0,
                minimumSize: const Size(48, 42),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                'merge local rows',
                style: AppTypography.sans(fontWeight: FontWeight.w600, color: colors.onPrimary),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showRecoveryCodeDialog(String recoveryCode, {required String heading}) async {
    var copied = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final colors = AppColors.of(ctx);
          return AlertDialog(
            backgroundColor: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: Text(
              heading,
              style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'we do not send reset emails. save this one-time code somewhere safe; losing both your password and this code locks your cloud account.',
                    style: AppTypography.bodySmall.copyWith(
                      color: colors.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.alertAmberMuted,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: SelectableText(
                      recoveryCode,
                      textAlign: TextAlign.center,
                      style: AppTypography.mono(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colors.alertAmber,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 42),
                  side: BorderSide(color: colors.slateBlue.withValues(alpha: 0.45)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: recoveryCode));
                  if (ctx.mounted) setDialogState(() => copied = true);
                },
                child: Text(
                  copied ? 'copied' : 'copy code',
                  style: AppTypography.sans(
                    fontWeight: FontWeight.w600,
                    color: colors.slateBlue,
                  ),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.sage,
                  foregroundColor: colors.onPrimary,
                  elevation: 0,
                  minimumSize: const Size(48, 42),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  'i saved it',
                  style: AppTypography.sans(fontWeight: FontWeight.w600, color: colors.onPrimary),
                ),
              ),
            ],
          );
        },
      ),
    );
    widget.viewModel.clearRecoveryCode();
  }

  Future<void> _submit({bool? mergeCustomLocalIntoCloud}) async {
    setState(() => _localValidationError = null);
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;

    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _localValidationError = 'enter a valid email address');
      return;
    }
    if (_mode == _AuthMode.signIn) {
      if (password.isEmpty) {
        setState(() => _localValidationError = 'enter your password');
        return;
      }
      final timezoneId = await widget.viewModel.resolveDeviceTimezoneId();
      if (!mounted) return;
      final resolution = await widget.viewModel.loginAccount(
        email: email,
        password: password,
        timezoneId: timezoneId,
        mergeCustomLocalIntoCloud: mergeCustomLocalIntoCloud,
      );
      if (!mounted || resolution == null) return;
      if (resolution == OptInResolution.promptMergeOrCloudOnly) {
        final merge = await _showMergeOrCloudOnlyDialog();
        if (merge != null && mounted) {
          await _submit(mergeCustomLocalIntoCloud: merge);
        }
        return;
      }
      Navigator.pop(context, true);
      return;
    }

    if (password.length < 8) {
      setState(() => _localValidationError = 'password must be at least 8 characters');
      return;
    }

    if (_mode == _AuthMode.createAccount) {
      final name = _nameCtrl.text.trim().isEmpty
          ? email.split('@').first
          : _nameCtrl.text.trim();
      final timezoneId = await widget.viewModel.resolveDeviceTimezoneId();
      if (!mounted) return;
      final resolution = await widget.viewModel.registerAccount(
        email: email,
        password: password,
        displayName: name,
        timezoneId: timezoneId,
        uploadExistingLocalData: _uploadExistingLocal,
      );
      if (!mounted || resolution == null) return;
      final code = widget.viewModel.latestRecoveryCode;
      if (code != null) {
        await _showRecoveryCodeDialog(code, heading: 'save recovery code');
      }
      if (mounted) Navigator.pop(context, true);
      return;
    }

    final normalizedRecovery = _recoveryCtrl.text.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    if (normalizedRecovery.length != 16) {
      setState(() => _localValidationError = 'enter your 16-character recovery code');
      return;
    }
    final nextCode = await widget.viewModel.resetPasswordWithRecoveryCode(
      email: email,
      recoveryCode: _recoveryCtrl.text,
      newPassword: password,
    );
    if (!mounted || nextCode == null) return;
    await _showRecoveryCodeDialog(nextCode, heading: 'new recovery code');
    if (mounted) {
      _recoveryCtrl.clear();
      _passwordCtrl.clear();
      setState(() => _mode = _AuthMode.signIn);
    }
  }

  InputDecoration _fieldDecoration(
    BuildContext context, {
    required String hint,
    Widget? suffixIcon,
  }) {
    final colors = AppColors.of(context);
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTypography.sans(fontSize: 13, color: colors.textTertiary),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: colors.surface,
    );
  }

  Widget _modeButton(BuildContext context, _AuthMode mode, String label) {
    return Expanded(child: _modeButtonWide(context, mode, label));
  }

  Widget _modeButtonWide(BuildContext context, _AuthMode mode, String label) {
    final colors = AppColors.of(context);
    final selected = _mode == mode;
    return FocusableSurface(
      semanticLabel: label,
      semanticSelected: selected,
      shrinkWrap: false,
      haptic: SurfaceHaptic.selection,
      minHeight: 36,
      borderRadius: BorderRadius.circular(10),
      decoration: BoxDecoration(
        color: selected ? colors.surfaceElevated : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      onTap: () {
        setState(() {
          _mode = mode;
          _localValidationError = null;
        });
      },
      child: Text(
        label,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.sans(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? colors.textPrimary : colors.textSecondary,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final colors = AppColors.of(context);
        final error = _localValidationError ?? vm.errorMessage;
        final primaryLabel = switch (_mode) {
          _AuthMode.signIn => vm.isSyncing ? 'signing in...' : 'sign in & enable partner mode',
          _AuthMode.createAccount =>
            vm.isSyncing ? 'creating account...' : 'create account & get recovery code',
          _AuthMode.resetPassword => vm.isSyncing ? 'resetting...' : 'reset password',
        };

        return Scaffold(
          appBar: AppBar(
            backgroundColor: colors.background,
            elevation: 0,
            title: Text(
              'enable partner mode',
              style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.alertAmberMuted,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'requires internet',
                      style: AppTypography.sans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: colors.alertAmber,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.alertAmberMuted,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    'partner mode stores schedules and logs on cloudflare d1 (tls + at-rest, not end-to-end encrypted). emails are unverified and fcm sends opaque wakeup ids only. offline mode stays 100% local.',
                    style: AppTypography.bodySmall.copyWith(
                      color: colors.textPrimary,
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: MediaQuery.textScalerOf(context).scale(1.0) > 1.35
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _modeButtonWide(context, _AuthMode.signIn, 'sign in'),
                            _modeButtonWide(context, _AuthMode.createAccount, 'create account'),
                            _modeButtonWide(context, _AuthMode.resetPassword, 'reset'),
                          ],
                        )
                      : Row(
                          children: [
                            _modeButton(context, _AuthMode.signIn, 'sign in'),
                            _modeButton(context, _AuthMode.createAccount, 'create account'),
                            _modeButton(context, _AuthMode.resetPassword, 'reset'),
                          ],
                        ),
                ),
                const SizedBox(height: 14),
                if (error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.alertRedMuted,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      error.toLowerCase(),
                      style: AppTypography.bodySmall.copyWith(color: colors.alertRed),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  'email address',
                  style: AppTypography.labelMono.copyWith(color: colors.textSecondary),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  style: AppTypography.mono(color: colors.textPrimary),
                  decoration: _fieldDecoration(context, hint: 'you@example.com'),
                ),
                if (_mode == _AuthMode.createAccount) ...[
                  const SizedBox(height: 12),
                  Text(
                    'display name',
                    style: AppTypography.labelMono.copyWith(color: colors.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _nameCtrl,
                    style: AppTypography.mono(color: colors.textPrimary),
                    decoration: _fieldDecoration(context, hint: 'mom / rahul'),
                  ),
                ],
                if (_mode == _AuthMode.resetPassword) ...[
                  const SizedBox(height: 12),
                  Text(
                    '16-character recovery code',
                    style: AppTypography.labelMono.copyWith(color: colors.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _recoveryCtrl,
                    textCapitalization: TextCapitalization.characters,
                    style: AppTypography.mono(color: colors.textPrimary),
                    decoration: _fieldDecoration(context, hint: 'ABCD-EFGH-JKLM-NPQR'),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  _mode == _AuthMode.resetPassword ? 'new password (min 8 chars)' : 'password',
                  style: AppTypography.labelMono.copyWith(color: colors.textSecondary),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _passwordCtrl,
                  obscureText: _obscurePassword,
                  style: AppTypography.mono(color: colors.textPrimary),
                  decoration: _fieldDecoration(
                    context,
                    hint: _mode == _AuthMode.signIn ? 'your password' : 'at least 8 characters',
                    suffixIcon: IconButton(
                      tooltip: _obscurePassword ? 'show password' : 'hide password',
                      icon: Icon(
                        _obscurePassword ? Icons.visibility : Icons.visibility_off,
                        color: colors.textSecondary,
                      ),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                ),
                if (_mode == _AuthMode.createAccount) ...[
                  const SizedBox(height: 14),
                  Material(
                    color: colors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: RadioGroup<bool>(
                        groupValue: _uploadExistingLocal,
                        onChanged: (v) {
                          if (v != null) setState(() => _uploadExistingLocal = v);
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'first opt-in data choice',
                              style: AppTypography.mono(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                              ),
                            ),
                            RadioListTile<bool>(
                              value: true,
                              contentPadding: EdgeInsets.zero,
                              activeColor: colors.sage,
                              title: Text(
                                'upload existing local vault (recommended)',
                                style: AppTypography.mono(fontSize: 12.5, color: colors.textPrimary),
                              ),
                            ),
                            RadioListTile<bool>(
                              value: false,
                              contentPadding: EdgeInsets.zero,
                              activeColor: colors.slateBlue,
                              title: Text(
                                'start fresh on cloud',
                                style: AppTypography.mono(fontSize: 12.5, color: colors.textPrimary),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.slateBlue,
                    foregroundColor: colors.onPrimary,
                    elevation: 0,
                    minimumSize: const Size(double.infinity, 44),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: vm.isSyncing ? null : () => _submit(),
                  child: Text(
                    primaryLabel,
                    textAlign: TextAlign.center,
                    style: AppTypography.sans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: colors.onPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
