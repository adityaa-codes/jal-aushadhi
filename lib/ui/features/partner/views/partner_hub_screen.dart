import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../../domain/models/partner/partner_scopes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../../../core/widgets/icon_tile_badge.dart';
import '../view_models/partner_view_model.dart';
import 'partner_alerts_screen.dart';
import 'partner_auth_screen.dart';
import 'partner_conflicts_screen.dart';
import 'partner_detail_screen.dart';

/// Calm v2 Partner / Online Mode Hub screen matching the tonal borderless design system.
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            'enter partner code',
            style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
          ),
          content: TextField(
            controller: ctrl,
            textCapitalization: TextCapitalization.characters,
            style: AppTypography.mono(fontSize: 16, color: colors.textPrimary),
            decoration: const InputDecoration(hintText: 'ABCD-1234'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('cancel', style: AppTypography.sans(color: colors.textSecondary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.slateBlue,
                foregroundColor: colors.onPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: Text(
                'claim code',
                style: AppTypography.sans(fontWeight: FontWeight.w600, color: colors.onPrimary),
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
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
                    style: AppTypography.bodySmall.copyWith(
                      color: colors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (dialogError != null) ...[
                    Text(
                      dialogError!.toLowerCase(),
                      style: AppTypography.bodySmall.copyWith(color: colors.alertRed),
                    ),
                    const SizedBox(height: 8),
                  ],
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    style: AppTypography.bodyMedium.copyWith(color: colors.textPrimary),
                    decoration: const InputDecoration(hintText: 'new email address'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: passwordCtrl,
                    obscureText: obscure,
                    style: AppTypography.bodyMedium.copyWith(color: colors.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'current password',
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                          color: colors.textSecondary,
                          size: 18,
                        ),
                        onPressed: () => setDialogState(() => obscure = !obscure),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(ctx),
                child: Text('cancel', style: AppTypography.sans(color: colors.textSecondary)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.slateBlue,
                  foregroundColor: colors.onPrimary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
                            dialogError =
                                widget.viewModel.errorMessage ?? 'could not update email';
                          });
                        }
                      },
                child: Text(
                  saving ? 'updating...' : 'update email',
                  style: AppTypography.sans(fontWeight: FontWeight.w600, color: colors.onPrimary),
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            'leave online mode',
            style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
          ),
          content: Text(
            'pause syncing while keeping your cloud copy, or delete your cloud account and revoke every partner link.',
            style: AppTypography.bodySmall.copyWith(
              color: colors.textSecondary,
              height: 1.45,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('cancel', style: AppTypography.sans(color: colors.textSecondary)),
            ),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: colors.textPrimary.withValues(alpha: 0.16)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => Navigator.pop(ctx, 'pause'),
              child: Text(
                'pause sync',
                style: AppTypography.sans(
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.alertRed,
                foregroundColor: colors.onPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => Navigator.pop(ctx, 'delete'),
              child: Text(
                'delete cloud data',
                style: AppTypography.sans(fontWeight: FontWeight.w600, color: colors.onPrimary),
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
          backgroundColor: colors.background,
          appBar: AppBar(
            backgroundColor: colors.background,
            elevation: 0,
            title: Text(
              'partner mode',
              style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: online ? colors.sageMuted : colors.surface,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: online ? colors.sage : colors.textTertiary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          online ? (vm.isSyncing ? 'syncing' : 'online') : 'offline',
                          style: AppTypography.sans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: online ? colors.sage : colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                if (vm.errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.alertRedMuted,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.error_outline_rounded, size: 17, color: colors.alertRed),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            vm.errorMessage!.toLowerCase(),
                            style: AppTypography.bodySmall.copyWith(color: colors.alertRed),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (vm.statusMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.sageMuted,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle_outline_rounded, size: 17, color: colors.sage),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            vm.statusMessage!.toLowerCase(),
                            style: AppTypography.bodySmall.copyWith(color: colors.sage),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (!online) ...[
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        IconTileBadge(
                          icon: Icons.group_outlined,
                          color: colors.slateBlue,
                          size: 40,
                          iconSize: 20,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'offline by default',
                          style: AppTypography.headlineSmall.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'turn on partner sharing only if you want to share schedules, track water, or get missed-dose alerts with family.',
                          style: AppTypography.bodySmall.copyWith(
                            color: colors.textSecondary,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: colors.slateBlue,
                              foregroundColor: colors.onPrimary,
                              elevation: 0,
                              minimumSize: const Size(double.infinity, 44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: _openSignIn,
                            child: Text(
                              'enable partner mode',
                              style: AppTypography.sans(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: colors.onPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  // Account summary card.
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            IconTileBadge(
                              icon: Icons.person_outline_rounded,
                              color: colors.slateBlue,
                              size: 36,
                              iconSize: 18,
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'signed in',
                                    style: AppTypography.sans(
                                      fontSize: 11.5,
                                      color: colors.textTertiary,
                                    ),
                                  ),
                                  Text(
                                    vm.syncState.email ?? 'signed in',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.mono(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FocusableSurface(
                              semanticLabel: 'sync now',
                              haptic: SurfaceHaptic.selection,
                              borderRadius: BorderRadius.circular(999),
                              decoration: BoxDecoration(
                                color: colors.slateBlueMuted,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                              onTap: vm.isSyncing ? null : vm.syncNow,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.sync_rounded, size: 14, color: colors.slateBlue),
                                  const SizedBox(width: 5),
                                  Text(
                                    'sync now',
                                    style: AppTypography.sans(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: colors.slateBlue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            FocusableSurface(
                              semanticLabel: 'change email',
                              haptic: SurfaceHaptic.selection,
                              borderRadius: BorderRadius.circular(999),
                              decoration: BoxDecoration(
                                color: colors.surfaceElevated,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                              onTap: vm.isSyncing ? null : _openChangeEmailDialog,
                              child: Text(
                                'change email',
                                style: AppTypography.sans(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            FocusableSurface(
                              semanticLabel: 'leave online mode',
                              haptic: SurfaceHaptic.selection,
                              borderRadius: BorderRadius.circular(999),
                              decoration: BoxDecoration(
                                color: colors.alertRedMuted,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                              onTap: vm.isSyncing ? null : _leaveOnlineMode,
                              child: Text(
                                'leave online mode',
                                style: AppTypography.sans(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: colors.alertRed,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (vm.openConflicts.isNotEmpty) ...[
                    FocusableSurface(
                      semanticLabel: 'review sync conflicts',
                      shrinkWrap: false,
                      borderRadius: BorderRadius.circular(14),
                      decoration: BoxDecoration(
                        color: colors.alertAmberMuted,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      onTap: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => PartnerConflictsScreen(viewModel: vm),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.compare_arrows_rounded, size: 18, color: colors.alertAmber),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${vm.openConflicts.length} edit awaiting review',
                              style: AppTypography.sans(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: colors.alertAmber,
                              ),
                            ),
                          ),
                          Text(
                            'review',
                            style: AppTypography.sans(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: colors.alertAmber,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(Icons.chevron_right_rounded, size: 17, color: colors.alertAmber),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  // Pair actions.
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: colors.sageMuted,
                            foregroundColor: colors.sage,
                            elevation: 0,
                            minimumSize: const Size(48, 42),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: vm.isSyncing ? null : vm.createInviteCode,
                          icon: const Icon(Icons.qr_code_2_rounded, size: 17),
                          label: Text(
                            'create invite code',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.sans(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: colors.sage,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: colors.slateBlueMuted,
                            foregroundColor: colors.slateBlue,
                            elevation: 0,
                            minimumSize: const Size(48, 42),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: vm.isSyncing ? null : _openEnterCodeDialog,
                          icon: const Icon(Icons.pin_outlined, size: 17),
                          label: Text(
                            'enter partner code',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.sans(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: colors.slateBlue,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (vm.latestInviteCode != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'invite code · 10m',
                            style: AppTypography.sans(
                              fontSize: 12,
                              color: colors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            vm.latestInviteCode!,
                            style: AppTypography.mono(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: colors.sage,
                              letterSpacing: 1.4,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              color: Colors.white,
                              padding: const EdgeInsets.all(10),
                              child: QrImageView(
                                data: 'jal-aushadhi://invite/${vm.latestInviteCode}',
                                version: QrVersions.auto,
                                size: 160,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'scan with partner phone camera or type the code',
                            style: AppTypography.bodySmall.copyWith(color: colors.textTertiary),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Row(
                      children: [
                        Text(
                          'linked partners',
                          style: AppTypography.sans(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${vm.activeLinkCount}/3',
                          style: AppTypography.mono(
                            fontSize: 11.5,
                            color: colors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (vm.links.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          IconTileBadge(
                            icon: Icons.person_add_alt_1_outlined,
                            color: colors.textTertiary,
                            size: 36,
                            iconSize: 18,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'no linked partners yet. share an invite code to connect.',
                              style: AppTypography.bodySmall.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  for (final link in vm.links) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: link.status == 'pending_owner_approval'
                            ? colors.alertAmberMuted
                            : colors.surface,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              IconTileBadge(
                                icon: link.status == 'pending_owner_approval'
                                    ? Icons.hourglass_top_rounded
                                    : Icons.person_rounded,
                                color: link.status == 'pending_owner_approval'
                                    ? colors.alertAmber
                                    : colors.sage,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      link.peerDisplayName.toLowerCase(),
                                      style: AppTypography.bodyMedium.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      link.status.replaceAll('_', ' ').toLowerCase(),
                                      style: AppTypography.sans(
                                        fontSize: 11.5,
                                        color: colors.textTertiary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (link.status == 'pending_owner_approval' &&
                              link.direction == 'outgoing_owner') ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(48, 40),
                                      side: BorderSide(color: colors.alertRed.withValues(alpha: 0.45)),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    onPressed: () => vm.revokeLink(link.id),
                                    child: Text(
                                      'decline',
                                      style: AppTypography.sans(
                                        fontWeight: FontWeight.w600,
                                        color: colors.alertRed,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: colors.sage,
                                      foregroundColor: colors.onPrimary,
                                      elevation: 0,
                                      minimumSize: const Size(48, 40),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    onPressed: () => vm.approveLink(
                                      linkId: link.id,
                                      applyMode: 'propose',
                                      scopes: const PartnerScopes(),
                                    ),
                                    child: Text(
                                      'approve',
                                      style: AppTypography.sans(
                                        fontWeight: FontWeight.w600,
                                        color: colors.onPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ] else if (link.isActive) ...[
                            const SizedBox(height: 10),
                            FocusableSurface(
                              semanticLabel: 'open ${link.peerDisplayName} regimen and logs',
                              shrinkWrap: false,
                              borderRadius: BorderRadius.circular(10),
                              decoration: BoxDecoration(
                                color: colors.surfaceElevated,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              onTap: () => Navigator.push<void>(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => PartnerDetailScreen(
                                    viewModel: vm,
                                    link: link,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'open regimen, scopes & logs',
                                      style: AppTypography.sans(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                    color: colors.textTertiary,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  // Secondary navigation card.
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        FocusableSurface(
                          semanticLabel: 'open alerts inbox',
                          shrinkWrap: false,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          onTap: () => Navigator.push<void>(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => PartnerAlertsScreen(viewModel: vm),
                            ),
                          ),
                          child: Row(
                            children: [
                              IconTileBadge(
                                icon: Icons.notifications_none_rounded,
                                color: vm.unreadAlertsCount > 0
                                    ? colors.alertAmber
                                    : colors.slateBlue,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'alerts inbox',
                                  style: AppTypography.bodyMedium.copyWith(
                                    color: colors.textPrimary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Text(
                                '${vm.unreadAlertsCount} unread',
                                style: AppTypography.mono(
                                  fontSize: 11.5,
                                  color: vm.unreadAlertsCount > 0
                                      ? colors.alertAmber
                                      : colors.textTertiary,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.chevron_right_rounded, size: 18, color: colors.textTertiary),
                            ],
                          ),
                        ),
                        Divider(
                          height: 4,
                          color: colors.textPrimary.withValues(alpha: 0.06),
                        ),
                        FocusableSurface(
                          semanticLabel: 'copy sync diagnostics',
                          shrinkWrap: false,
                          haptic: SurfaceHaptic.selection,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          onTap: vm.copyRedactedDiagnostics,
                          child: Row(
                            children: [
                              IconTileBadge(
                                icon: Icons.content_copy_rounded,
                                color: colors.textSecondary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'copy sync diagnostics',
                                  style: AppTypography.bodyMedium.copyWith(
                                    color: colors.textPrimary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded, size: 18, color: colors.textTertiary),
                            ],
                          ),
                        ),
                      ],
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
