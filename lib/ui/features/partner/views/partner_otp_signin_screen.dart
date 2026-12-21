import 'package:material_ui/material_ui.dart';
import '../../../../data/services/partner/sync_engine.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../view_models/partner_view_model.dart';

/// Email OTP opt-in screen designed from Stitch (`Partner Email OTP Sign-In`).
class PartnerOtpSignInScreen extends StatefulWidget {
  final PartnerViewModel viewModel;

  const PartnerOtpSignInScreen({
    super.key,
    required this.viewModel,
  });

  @override
  State<PartnerOtpSignInScreen> createState() => _PartnerOtpSignInScreenState();
}

class _PartnerOtpSignInScreenState extends State<PartnerOtpSignInScreen> {
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _otpCtrl = TextEditingController();
  bool _uploadExistingLocal = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _nameCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    await widget.viewModel.requestLoginOtp(_emailCtrl.text);
  }

  Future<void> _verify({bool? mergeCustomLocalIntoCloud}) async {
    final name = _nameCtrl.text.trim().isEmpty
        ? (_emailCtrl.text.split('@').first)
        : _nameCtrl.text.trim();
    final resolution = await widget.viewModel.verifyLoginOtp(
      code: _otpCtrl.text,
      displayName: name,
      timezoneId: DateTime.now().timeZoneName.contains('/')
          ? DateTime.now().timeZoneName
          : 'UTC',
      uploadExistingLocalData: _uploadExistingLocal,
      mergeCustomLocalIntoCloud: mergeCustomLocalIntoCloud,
    );
    if (!mounted || resolution == null) return;
    if (resolution == OptInResolution.promptMergeOrCloudOnly) {
      final merge = await showDialog<bool>(
        context: context,
        builder: (ctx) {
          final colors = AppColors.of(ctx);
          return AlertDialog(
            backgroundColor: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.zero,
              side: BorderSide(color: colors.alertAmber),
            ),
            title: Text(
              'existing cloud account',
              style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
            ),
            content: Text(
              'this device has custom local rows. merge them into your cloud account or use cloud data only?',
              style: AppTypography.mono(fontSize: 12.5, color: colors.textSecondary, height: 1.4),
            ),
            actions: [
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(
                  'use cloud only',
                  style: AppTypography.mono(color: colors.textPrimary),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.slateBlue,
                  foregroundColor: colors.onPrimary,
                  minimumSize: const Size(48, 48),
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  'merge local rows',
                  style: AppTypography.mono(fontWeight: FontWeight.w700, color: colors.onPrimary),
                ),
              ),
            ],
          );
        },
      );
      if (merge != null && mounted) {
        await _verify(mergeCustomLocalIntoCloud: merge);
      }
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final colors = AppColors.of(context);
        final codeSent = vm.pendingChallengeId != null;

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
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.alertAmberMuted,
                      border: Border.all(color: colors.alertAmber),
                    ),
                    child: Text(
                      'requires internet',
                      style: AppTypography.mono(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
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
                    border: Border.all(color: colors.alertAmber),
                  ),
                  child: Text(
                    'partner mode stores schedules and logs on cloudflare d1 (tls + at-rest, not end-to-end encrypted). fcm sends opaque wakeup ids only. offline mode stays 100% local.',
                    style: AppTypography.mono(
                      fontSize: 12,
                      color: colors.textPrimary,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (vm.errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colors.alertRedMuted,
                      border: Border.all(color: colors.alertRed),
                    ),
                    child: Text(
                      vm.errorMessage!,
                      style: AppTypography.mono(fontSize: 12, color: colors.alertRed),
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
                  decoration: InputDecoration(
                    hintText: 'you@example.com',
                    hintStyle: AppTypography.mono(color: colors.textTertiary),
                    filled: true,
                    fillColor: colors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.zero,
                      borderSide: BorderSide(color: colors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.zero,
                      borderSide: BorderSide(color: colors.border),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'display name',
                  style: AppTypography.labelMono.copyWith(color: colors.textSecondary),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _nameCtrl,
                  style: AppTypography.mono(color: colors.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'mom / rahul',
                    hintStyle: AppTypography.mono(color: colors.textTertiary),
                    filled: true,
                    fillColor: colors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.zero,
                      borderSide: BorderSide(color: colors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.zero,
                      borderSide: BorderSide(color: colors.border),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                    side: BorderSide(color: colors.slateBlue),
                    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                  ),
                  onPressed: vm.isSyncing ? null : _sendCode,
                  child: Text(
                    codeSent ? 'resend 6-digit code' : 'send 6-digit code',
                    style: AppTypography.mono(
                      fontWeight: FontWeight.w700,
                      color: colors.slateBlueLight,
                    ),
                  ),
                ),
                if (codeSent) ...[
                  const SizedBox(height: 18),
                  Text(
                    '6-digit verification code (expires in 10m)',
                    style: AppTypography.labelMono.copyWith(color: colors.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _otpCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    style: AppTypography.headlineMedium.copyWith(
                      color: colors.textPrimary,
                      letterSpacing: 6,
                    ),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: '000000',
                      hintStyle: AppTypography.headlineMedium.copyWith(
                        color: colors.textTertiary,
                        letterSpacing: 6,
                      ),
                      filled: true,
                      fillColor: colors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.zero,
                        borderSide: BorderSide(color: colors.border),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    decoration: BoxDecoration(
                      color: colors.surface,
                      border: Border.all(color: colors.border),
                    ),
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
                  const SizedBox(height: 16),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.slateBlue,
                      foregroundColor: colors.onPrimary,
                      minimumSize: const Size(double.infinity, 48),
                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                    ),
                    onPressed: vm.isSyncing ? null : () => _verify(),
                    child: Text(
                      vm.isSyncing ? 'verifying...' : 'verify & enable partner mode',
                      style: AppTypography.mono(
                        fontWeight: FontWeight.w700,
                        color: colors.onPrimary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
