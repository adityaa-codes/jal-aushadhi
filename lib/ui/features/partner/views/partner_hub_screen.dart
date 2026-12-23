import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../../domain/models/partner/partner_scopes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../view_models/partner_view_model.dart';
import 'partner_alerts_screen.dart';
import 'partner_auth_screen.dart';
import 'partner_conflicts_screen.dart';
import 'partner_detail_screen.dart';

/// Main Partner / Online Mode Hub screen designed from Stitch (`Partner Mode Hub`).
class PartnerHubScreen extends StatefulWidget {
  final PartnerViewModel viewModel;

  const PartnerHubScreen({super.key, required this.viewModel});

  @override
  State<PartnerHubScreen> createState() => _PartnerHubScreenState();
}

class _PartnerHubScreenState extends State<PartnerHubScreen> {
  @override
  void initState() {
    super.initState();
    if (!widget.viewModel.hasLoaded && !widget.viewModel.isLoading) {
      widget.viewModel.loadLocalState();
    }
  }

  Future<void> _openSignIn() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => PartnerAuthScreen(viewModel: widget.viewModel),
      ),
    );
    if (mounted) await widget.viewModel.loadLocalState();
  }

  Future<void> _openEnterCodeDialog() async {
    final ctrl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final colors = AppColors.of(ctx);
        return AlertDialog(
          backgroundColor: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
            side: BorderSide(color: colors.border),
          ),
          title: Text(
            'enter partner code',
            style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
          ),
          content: TextField(
            controller: ctrl,
            textCapitalization: TextCapitalization.characters,
            style: AppTypography.mono(fontSize: 16, color: colors.textPrimary),
            decoration: InputDecoration(
              hintText: 'ABCD-1234',
              hintStyle: AppTypography.mono(color: colors.textTertiary),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.zero,
                borderSide: BorderSide(color: colors.border),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('cancel', style: AppTypography.mono(color: colors.textSecondary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.slateBlue,
                foregroundColor: colors.onPrimary,
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
              ),
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: Text(
                'claim code',
                style: AppTypography.mono(fontWeight: FontWeight.w700, color: colors.onPrimary),
              ),
            ),
          ],
        );
      },
    );
    ctrl.dispose();
    if (code != null && code.trim().isNotEmpty) {
      await widget.viewModel.claimInviteCode(code);
    }
  }

  Future<void> _openChangeEmailDialog() async {
    final emailCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    var obscure = true;
    var saving = false;
    String? dialogError;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final colors = AppColors.of(ctx);
          return AlertDialog(
            backgroundColor: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.zero,
              side: BorderSide(color: colors.border),
            ),
            title: Text(
              'change email',
              style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'confirm your current password. other signed-in devices will be signed out.',
                    style: AppTypography.mono(
                      fontSize: 11.5,
                      color: colors.textSecondary,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (dialogError != null) ...[
                    Text(
                      dialogError!,
                      style: AppTypography.mono(fontSize: 11.5, color: colors.alertRed),
                    ),
                    const SizedBox(height: 8),
                  ],
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    style: AppTypography.mono(color: colors.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'new email address',
                      labelStyle: AppTypography.mono(fontSize: 11, color: colors.textSecondary),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.zero,
                        borderSide: BorderSide(color: colors.border),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: passwordCtrl,
                    obscureText: obscure,
                    style: AppTypography.mono(color: colors.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'current password',
                      labelStyle: AppTypography.mono(fontSize: 11, color: colors.textSecondary),
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscure ? Icons.visibility : Icons.visibility_off,
                          color: colors.textSecondary,
                        ),
                        onPressed: () => setDialogState(() => obscure = !obscure),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.zero,
                        borderSide: BorderSide(color: colors.border),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(ctx),
                child: Text('cancel', style: AppTypography.mono(color: colors.textSecondary)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.slateBlue,
                  foregroundColor: colors.onPrimary,
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                ),
                onPressed: saving
                    ? null
                    : () async {
                        setDialogState(() {
                          saving = true;
                          dialogError = null;
                        });
                        final ok = await widget.viewModel.changeEmail(
                          currentPassword: passwordCtrl.text,
                          newEmail: emailCtrl.text,
                        );
                        if (!ctx.mounted) return;
                        if (ok) {
                          Navigator.pop(ctx);
                        } else {
                          setDialogState(() {
                            saving = false;
                            dialogError = widget.viewModel.errorMessage ?? 'could not update email';
                          });
                        }
                      },
                child: Text(
                  saving ? 'updating...' : 'update email',
                  style: AppTypography.mono(fontWeight: FontWeight.w700, color: colors.onPrimary),
                ),
              ),
            ],
          );
        },
      ),
    );
    emailCtrl.dispose();
    passwordCtrl.dispose();
  }

  Future<void> _leaveOnlineMode() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final colors = AppColors.of(ctx);
        return AlertDialog(
          backgroundColor: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
            side: BorderSide(color: colors.alertRed),
          ),
          title: Text(
            'leave online mode',
            style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
          ),
          content: Text(
            'pause syncing while keeping your cloud copy, or delete your cloud account and revoke every partner link.',
            style: AppTypography.mono(fontSize: 12.5, color: colors.textSecondary, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('cancel', style: AppTypography.mono(color: colors.textSecondary)),
            ),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: colors.border),
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
              ),
              onPressed: () => Navigator.pop(ctx, 'pause'),
              child: Text('pause sync', style: AppTypography.mono(color: colors.textPrimary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.alertRed,
                foregroundColor: colors.onPrimary,
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
              ),
              onPressed: () => Navigator.pop(ctx, 'delete'),
              child: Text(
                'delete cloud data',
                style: AppTypography.mono(fontWeight: FontWeight.w700, color: colors.onPrimary),
              ),
            ),
          ],
        );
      },
    );
    if (choice == 'pause') {
      await widget.viewModel.leaveOnlineMode(deleteCloudData: false);
    } else if (choice == 'delete') {
      await widget.viewModel.leaveOnlineMode(deleteCloudData: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final colors = AppColors.of(context);
        final online = vm.syncState.isOnlineMode;

        return Scaffold(
          appBar: AppBar(
            backgroundColor: colors.background,
            elevation: 0,
            title: Text(
              'partner mode',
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
                      color: online ? colors.slateBlueMuted : colors.surfaceElevated,
                      border: Border.all(
                        color: online ? colors.slateBlue : colors.border,
                      ),
                    ),
                    child: Text(
                      online ? (vm.isSyncing ? 'online · syncing' : 'online') : 'offline',
                      style: AppTypography.mono(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: online ? colors.slateBlueLight : colors.textSecondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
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
                if (vm.statusMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colors.sageMuted,
                      border: Border.all(color: colors.sage),
                    ),
                    child: Text(
                      vm.statusMessage!,
                      style: AppTypography.mono(fontSize: 12, color: colors.sageLight),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (!online) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      border: Border.all(color: colors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'offline by default',
                          style: AppTypography.mono(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'enable opt-in partner mode (requires internet) to share regimens, track water schedules, manage medicines, and receive missed-dose alerts.',
                          style: AppTypography.mono(
                            fontSize: 12,
                            color: colors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: colors.slateBlue,
                            foregroundColor: colors.onPrimary,
                            minimumSize: const Size(double.infinity, 48),
                            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                          ),
                          onPressed: _openSignIn,
                          child: Text(
                            'enable partner mode',
                            style: AppTypography.mono(
                              fontWeight: FontWeight.w700,
                              color: colors.onPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      border: Border.all(color: colors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          vm.syncState.email ?? 'signed in',
                          style: AppTypography.mono(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(48, 44),
                                side: BorderSide(color: colors.slateBlue),
                                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                              ),
                              onPressed: vm.isSyncing ? null : vm.syncNow,
                              child: Text(
                                'sync now',
                                style: AppTypography.mono(color: colors.slateBlueLight),
                              ),
                            ),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(48, 44),
                                side: BorderSide(color: colors.border),
                                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                              ),
                              onPressed: vm.isSyncing ? null : _openChangeEmailDialog,
                              child: Text(
                                'change email',
                                style: AppTypography.mono(color: colors.textPrimary),
                              ),
                            ),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(48, 44),
                                side: BorderSide(color: colors.alertRed),
                                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                              ),
                              onPressed: vm.isSyncing ? null : _leaveOnlineMode,
                              child: Text(
                                'leave online mode',
                                style: AppTypography.mono(color: colors.alertRed),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (vm.openConflicts.isNotEmpty) ...[
                    InkWell(
                      onTap: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => PartnerConflictsScreen(viewModel: vm),
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.alertAmberMuted,
                          border: Border.all(color: colors.alertAmber),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${vm.openConflicts.length} sync conflict awaiting review',
                                style: AppTypography.mono(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: colors.alertAmber,
                                ),
                              ),
                            ),
                            Text(
                              'review',
                              style: AppTypography.mono(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            side: BorderSide(color: colors.sage),
                            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                          ),
                          onPressed: vm.isSyncing ? null : vm.createInviteCode,
                          child: Text(
                            'create invite code',
                            style: AppTypography.mono(fontSize: 12, color: colors.sageLight),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            side: BorderSide(color: colors.slateBlue),
                            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                          ),
                          onPressed: vm.isSyncing ? null : _openEnterCodeDialog,
                          child: Text(
                            'enter partner code',
                            style: AppTypography.mono(fontSize: 12, color: colors.slateBlueLight),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (vm.latestInviteCode != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated,
                        border: Border.all(color: colors.sage),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'invite code (10m): ${vm.latestInviteCode}',
                            style: AppTypography.headlineSmall.copyWith(color: colors.sageLight),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 10),
                          Container(
                            color: Colors.white,
                            padding: const EdgeInsets.all(8),
                            child: QrImageView(
                              data: 'jal-aushadhi://invite/${vm.latestInviteCode}',
                              version: QrVersions.auto,
                              size: 160,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'scan with partner system camera or enter code (no camera permission needed).',
                            style: AppTypography.mono(fontSize: 11, color: colors.textSecondary),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    'linked partners (${vm.activeLinkCount}/3)',
                    style: AppTypography.labelMono.copyWith(color: colors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  for (final link in vm.links) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border.all(
                          color: link.status == 'pending_owner_approval'
                              ? colors.alertAmber
                              : colors.border,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${link.peerDisplayName.toLowerCase()} · ${link.status.replaceAll('_', ' ')}',
                            style: AppTypography.mono(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (link.status == 'pending_owner_approval' &&
                              link.direction == 'outgoing_owner')
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(48, 44),
                                      side: BorderSide(color: colors.alertRed),
                                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                                    ),
                                    onPressed: () => vm.revokeLink(link.id),
                                    child: Text(
                                      'decline',
                                      style: AppTypography.mono(color: colors.alertRed),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: colors.sage,
                                      foregroundColor: colors.onPrimary,
                                      minimumSize: const Size(48, 44),
                                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                                    ),
                                    onPressed: () => vm.approveLink(
                                      linkId: link.id,
                                      applyMode: 'propose',
                                      scopes: const PartnerScopes(),
                                    ),
                                    child: Text(
                                      'approve',
                                      style: AppTypography.mono(
                                        fontWeight: FontWeight.w700,
                                        color: colors.onPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          else if (link.isActive)
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(double.infinity, 44),
                                side: BorderSide(color: colors.border),
                                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                              ),
                              onPressed: () => Navigator.push<void>(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => PartnerDetailScreen(
                                    viewModel: vm,
                                    link: link,
                                  ),
                                ),
                              ),
                              child: Text(
                                'open regimen, scopes & logs',
                                style: AppTypography.mono(color: colors.textPrimary),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 48),
                      side: BorderSide(color: colors.border),
                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                    ),
                    onPressed: () => Navigator.push<void>(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => PartnerAlertsScreen(viewModel: vm),
                      ),
                    ),
                    child: Text(
                      'open alerts inbox (${vm.unreadAlertsCount} unread)',
                      style: AppTypography.mono(color: colors.textPrimary),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 48),
                      side: BorderSide(color: colors.border),
                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                    ),
                    onPressed: vm.copyRedactedDiagnostics,
                    child: Text(
                      'copy sync diagnostics',
                      style: AppTypography.mono(color: colors.textSecondary),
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
