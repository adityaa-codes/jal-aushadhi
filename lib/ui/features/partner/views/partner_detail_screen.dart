import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../../../../domain/models/partner/hydration_profile.dart';
import '../../../../domain/models/partner/partner_link.dart';
import '../../../../domain/models/partner/partner_scopes.dart';
import '../../../../domain/models/user_settings.dart';
import '../../../../domain/utils/meal_anchor.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/compact_switch.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../../../core/widgets/icon_tile_badge.dart';
import '../../../core/widgets/monochrome_fill_bar.dart';
import '../view_models/partner_view_model.dart';
import 'dialogs/partner_hydration_form_modal.dart';
import 'dialogs/partner_medicine_form_modal.dart';
import 'widgets/partner_context_banner.dart';

/// Calm v2 partner regimen, scopes/proposals, and logs/audit screen.
class PartnerDetailScreen extends StatefulWidget {
  final PartnerViewModel viewModel;
  final PartnerLink link;

  const PartnerDetailScreen({
    super.key,
    required this.viewModel,
    required this.link,
  });

  @override
  State<PartnerDetailScreen> createState() => _PartnerDetailScreenState();
}

class _PartnerDetailScreenState extends State<PartnerDetailScreen> {
  int _tab = 0; // 0: regimen, 1: scopes & proposals, 2: logs & audit

  @override
  void initState() {
    super.initState();
    widget.viewModel.loadPartnerData(widget.link.ownerUserId);
    widget.viewModel.loadAuditLogs(widget.link.ownerUserId);
  }

  PartnerLink _liveLink() {
    for (final l in widget.viewModel.links) {
      if (l.id == widget.link.id) return l;
    }
    return widget.link;
  }

  Future<void> _updateScope(
    PartnerLink link,
    PartnerScopes next, {
    String? applyMode,
  }) async {
    await widget.viewModel.updateLinkScopes(
      linkId: link.id,
      applyMode: applyMode ?? link.applyMode,
      scopes: next,
    );
  }

  Future<void> _confirmAndRevoke(PartnerLink link) async {
    final ok = await confirmPartnerAction(
      context,
      ownerName: link.peerDisplayName,
      title: 'revoke partner link',
      actionLabel: 'revoke link',
      detail:
          'disconnect ${link.peerDisplayName.toLowerCase()}? queued requests will stop with 410.',
      isDestructive: true,
    );
    if (!ok || !mounted) return;
    final done = await widget.viewModel.revokeLink(link.id);
    if (done && mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final colors = AppColors.of(context);
        final vm = widget.viewModel;
        final link = _liveLink();
        final isOwner = link.direction == 'outgoing_owner';
        final proposals = vm.partnerProposals;

        return Scaffold(
          backgroundColor: colors.background,
          appBar: AppBar(
            backgroundColor: colors.background,
            elevation: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  link.peerDisplayName.toLowerCase(),
                  style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
                ),
                Text(
                  link.peerTimezoneId.toLowerCase(),
                  style: AppTypography.mono(fontSize: 11, color: colors.textTertiary),
                ),
              ],
            ),
          ),
          body: SafeArea(
            child: Column(
              children: [
                if (!isOwner)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: colors.alertAmberMuted,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      link.scopes.canManageMeds || link.scopes.canLogOnBehalf
                          ? "managing ${link.peerDisplayName.toLowerCase()}'s regimen"
                          : "viewing ${link.peerDisplayName.toLowerCase()}'s regimen",
                      style: AppTypography.sans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colors.alertAmber,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        _TabChip(
                          label: 'regimen',
                          active: _tab == 0,
                          onTap: () => setState(() => _tab = 0),
                        ),
                        _TabChip(
                          label:
                              'proposals (${proposals.where((p) => p.status == 'pending').length})',
                          active: _tab == 1,
                          onTap: () => setState(() => _tab = 1),
                        ),
                        _TabChip(
                          label: 'logs & audit',
                          active: _tab == 2,
                          onTap: () => setState(() => _tab = 2),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey<int>(_tab),
                    tween: Tween<double>(begin: 0.0, end: 1.0),
                    duration: AppMotion.durationOf(context, AppMotion.fast),
                    curve: AppMotion.curve,
                    builder: (context, t, child) => Opacity(
                      opacity: 0.85 + (0.15 * t),
                      child: child,
                    ),
                    child: IndexedStack(
                      index: _tab,
                      children: [
                        _buildRegimenTab(colors, vm, link, isOwner),
                        _buildScopesAndProposalsTab(colors, vm, link, isOwner),
                        _buildLogsAndAuditTab(colors, vm),
                      ],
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

  Widget _buildRegimenTab(
    AppColorTokens colors,
    PartnerViewModel vm,
    PartnerLink link,
    bool isOwner,
  ) {
    final profile = vm.partnerHydrationProfile;
    final totalWaterMl = vm.partnerWaterLogs.fold<int>(0, (sum, w) => sum + w.amountMl);
    final targetMl = profile?.toScheduleSettings().effectiveDailyTargetMl ??
        const UserSettings().effectiveDailyTargetMl;
    final progress = targetMl > 0 ? (totalWaterMl / targetMl).clamp(0.0, 1.0) : 0.0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            FocusableSurface(
              semanticLabel: 'nudge water',
              haptic: SurfaceHaptic.selection,
              borderRadius: BorderRadius.circular(999),
              decoration: BoxDecoration(
                color: colors.slateBlueMuted,
                borderRadius: BorderRadius.circular(999),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              onTap: () async {
                final ok = await confirmPartnerAction(
                  context,
                  ownerName: link.peerDisplayName,
                  title: 'send water nudge',
                  actionLabel: 'send nudge',
                );
                if (ok) await vm.sendNudge(linkId: link.id, kind: 'water');
              },
              child: Text(
                'nudge water',
                style: AppTypography.sans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colors.slateBlue,
                ),
              ),
            ),
            FocusableSurface(
              semanticLabel: 'check in on dose',
              haptic: SurfaceHaptic.selection,
              borderRadius: BorderRadius.circular(999),
              decoration: BoxDecoration(
                color: colors.sageMuted,
                borderRadius: BorderRadius.circular(999),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              onTap: () async {
                final ok = await confirmPartnerAction(
                  context,
                  ownerName: link.peerDisplayName,
                  title: 'dose check-in',
                  actionLabel: 'send check-in',
                );
                if (ok) await vm.sendNudge(linkId: link.id, kind: 'dose_checkin');
              },
              child: Text(
                'check in on dose',
                style: AppTypography.sans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colors.sage,
                ),
              ),
            ),
            FocusableSurface(
              semanticLabel: 'export partner pdf',
              haptic: SurfaceHaptic.selection,
              borderRadius: BorderRadius.circular(999),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(999),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              onTap: () => vm.exportPartnerPdf(link),
              child: Text(
                'export partner pdf',
                style: AppTypography.sans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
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
                    icon: Icons.water_drop_rounded,
                    color: colors.slateBlue,
                    size: 30,
                    iconSize: 15,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'hydration schedule',
                      style: AppTypography.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    '$totalWaterMl / $targetMl ml',
                    style: AppTypography.mono(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colors.slateBlue,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              MonochromeFillBar(
                progress: progress,
                fillColor: colors.slateBlue,
                height: 6,
                semanticLabel: '${link.peerDisplayName} hydration progress',
              ),
              if (profile != null) ...[
                const SizedBox(height: 8),
                Text(
                  _hydrationSubtitle(profile),
                  style: AppTypography.mono(fontSize: 11, color: colors.textTertiary),
                ),
              ],
              if (!isOwner && link.scopes.canManageWaterSettings) ...[
                const SizedBox(height: 10),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 40),
                    side: BorderSide(color: colors.slateBlue.withValues(alpha: 0.45)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () async {
                    final payload = await showPartnerHydrationFormDialog(
                      context,
                      ownerName: link.peerDisplayName,
                      isProposeMode: link.applyMode != 'direct',
                      existing: profile,
                      fallbackTimezoneId: link.peerTimezoneId,
                    );
                    if (payload == null) return;
                    await vm.savePartnerHydrationProfile(
                      ownerUserId: link.ownerUserId,
                      payload: payload,
                    );
                  },
                  child: Text(
                    link.applyMode == 'direct'
                        ? 'edit water schedule'
                        : 'propose water schedule change',
                    style: AppTypography.sans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: colors.slateBlue,
                    ),
                  ),
                ),
              ],
              if (!isOwner && link.scopes.canLogOnBehalf) ...[
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.slateBlue,
                    foregroundColor: colors.onPrimary,
                    elevation: 0,
                    minimumSize: const Size(double.infinity, 42),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () async {
                    final ok = await confirmPartnerAction(
                      context,
                      ownerName: link.peerDisplayName,
                      title: 'log 250 ml water',
                      actionLabel: 'log for ${link.peerDisplayName}',
                      detail:
                          "add 250 ml to ${link.peerDisplayName.toLowerCase()}'s water log?",
                    );
                    if (ok) {
                      await vm.logWaterForPartner(
                        ownerUserId: link.ownerUserId,
                        amountMl: 250,
                      );
                    }
                  },
                  child: Text(
                    'log 250 ml for ${link.peerDisplayName.toLowerCase()}',
                    style: AppTypography.sans(
                      fontWeight: FontWeight.w600,
                      color: colors.onPrimary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'medicines (${vm.partnerMedicines.length})',
              style: AppTypography.sans(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
            if (!isOwner && link.scopes.canManageMeds)
              TextButton(
                onPressed: () async {
                  final payload = await showPartnerMedicineFormDialog(
                    context,
                    ownerName: link.peerDisplayName,
                    isProposeMode: link.applyMode != 'direct',
                  );
                  if (payload == null) return;
                  await vm.savePartnerMedicine(
                    ownerUserId: link.ownerUserId,
                    payload: payload,
                  );
                },
                child: Text(
                  link.applyMode == 'direct' ? '+ add med' : '+ propose med',
                  style: AppTypography.sans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: colors.sage,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (vm.partnerMedicines.isEmpty)
          Text(
            'no synced medicines available.',
            style: AppTypography.bodySmall.copyWith(color: colors.textTertiary),
          ),
        for (final med in vm.partnerMedicines) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: med.isCritical ? colors.alertRedMuted : colors.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${med.name.toLowerCase()} · ${med.dosage} ${med.unit.toLowerCase()}',
                  style: AppTypography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${med.scheduledTime} · ${med.frequency.toLowerCase()} · stock: ${med.currentStock}${med.isLowStock ? " (low)" : ""}',
                  style: AppTypography.mono(
                    fontSize: 11.5,
                    color: med.isLowStock ? colors.alertAmber : colors.textTertiary,
                  ),
                ),
                if (!isOwner && link.scopes.canManageMeds) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 38),
                            side: BorderSide(color: colors.textPrimary.withValues(alpha: 0.14)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () async {
                            final rev = await vm.getPartnerMedicineServerRev(
                              link.ownerUserId,
                              med.id,
                            );
                            if (!mounted || rev == null) return;
                            final payload = await showPartnerMedicineFormDialog(
                              context,
                              ownerName: link.peerDisplayName,
                              isProposeMode: link.applyMode != 'direct',
                              existing: med,
                            );
                            if (payload == null) return;
                            payload['expectedRev'] = rev;
                            await vm.savePartnerMedicine(
                              ownerUserId: link.ownerUserId,
                              existingMedId: med.id,
                              payload: payload,
                            );
                          },
                          child: Text(
                            link.applyMode == 'direct' ? 'edit' : 'propose edit',
                            style: AppTypography.sans(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 38),
                          side: BorderSide(color: colors.alertRed.withValues(alpha: 0.45)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () async {
                          final ok = await confirmPartnerAction(
                            context,
                            ownerName: link.peerDisplayName,
                            title: 'remove medicine',
                            actionLabel: link.applyMode == 'direct' ? 'remove' : 'propose remove',
                            detail:
                                "remove ${med.name} from ${link.peerDisplayName.toLowerCase()}'s schedule?",
                            isDestructive: true,
                          );
                          if (!ok) return;
                          final rev = await vm.getPartnerMedicineServerRev(
                            link.ownerUserId,
                            med.id,
                          );
                          if (rev == null) return;
                          await vm.deletePartnerMedicine(
                            ownerUserId: link.ownerUserId,
                            medId: med.id,
                            expectedRev: rev,
                          );
                        },
                        child: Text(
                          'remove',
                          style: AppTypography.sans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colors.alertRed,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (!isOwner && link.scopes.canLogOnBehalf) ...[
                  const SizedBox(height: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.sage,
                      foregroundColor: colors.onPrimary,
                      elevation: 0,
                      minimumSize: const Size(double.infinity, 40),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () async {
                      final ok = await confirmPartnerAction(
                        context,
                        ownerName: link.peerDisplayName,
                        title: 'mark dose taken',
                        actionLabel: 'mark taken',
                        detail:
                            "mark ${med.name} ${med.dosage} ${med.unit} taken for ${link.peerDisplayName.toLowerCase()}?",
                      );
                      if (ok) {
                        await vm.logDoseForPartner(
                          ownerUserId: link.ownerUserId,
                          medicineId: med.id,
                          action: 'taken',
                        );
                      }
                    },
                    child: Text(
                      'mark taken for ${link.peerDisplayName.toLowerCase()}',
                      style: AppTypography.sans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: colors.onPrimary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  String _hydrationSubtitle(HydrationProfile profile) {
    return 'wake ${profile.wakeTime} · sleep ${profile.sleepTime} · pause ${profile.pauseBeforeMealMinutes}m/${profile.pauseAfterMealMinutes}m';
  }

  List<String> _formatProposalLines(String rawJson) {
    try {
      final decoded = json.decode(rawJson);
      if (decoded is Map<String, dynamic>) {
        final lines = formatReadableDiffLines(decoded);
        if (lines.isNotEmpty) return lines;
      }
    } catch (_) {}
    return const ['schedule change'];
  }

  Widget _buildScopesAndProposalsTab(
    AppColorTokens colors,
    PartnerViewModel vm,
    PartnerLink link,
    bool isOwner,
  ) {
    final s = link.scopes;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        for (final p in vm.partnerProposals) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.status == 'pending' ? colors.alertAmberMuted : colors.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${p.proposerDisplayName.toLowerCase()} · ${p.action} ${p.entityType.replaceAll('_', ' ')}',
                  style: AppTypography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: p.status == 'pending' ? colors.alertAmber : colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'status: ${p.status.toLowerCase()}',
                  style: AppTypography.sans(fontSize: 11.5, color: colors.textTertiary),
                ),
                const SizedBox(height: 6),
                ..._formatProposalLines(p.payloadJson).map(
                  (line) => Text(
                    line,
                    style: AppTypography.mono(fontSize: 11.5, color: colors.textSecondary),
                  ),
                ),
                if (isOwner && p.status == 'pending') ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 40),
                            side: BorderSide(color: colors.alertRed.withValues(alpha: 0.45)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () => vm.decideProposal(
                            ownerUserId: link.ownerUserId,
                            proposalId: p.id,
                            decision: 'reject',
                          ),
                          child: Text(
                            'reject',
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
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () => vm.decideProposal(
                            ownerUserId: link.ownerUserId,
                            proposalId: p.id,
                            decision: 'approve',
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
                ],
              ],
            ),
          ),
        ],
        if (isOwner) ...[
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                _ScopeSwitchRow(
                  label: 'direct apply mode',
                  subtitle: 'off asks for approval first',
                  value: link.applyMode == 'direct',
                  activeColor: colors.alertAmber,
                  onChanged: (v) =>
                      _updateScope(link, s, applyMode: v ? 'direct' : 'propose'),
                ),
                Divider(height: 4, color: colors.textPrimary.withValues(alpha: 0.06)),
                _ScopeSwitchRow(
                  label: 'can manage medicines',
                  value: s.canManageMeds,
                  activeColor: colors.sage,
                  onChanged: (v) => _updateScope(
                    link,
                    PartnerScopes(
                      canViewMeds: s.canViewMeds,
                      canManageMeds: v,
                      canViewWater: s.canViewWater,
                      canManageWaterSettings: s.canManageWaterSettings,
                      canViewLogs: s.canViewLogs,
                      canLogOnBehalf: s.canLogOnBehalf,
                      canReceiveAlerts: s.canReceiveAlerts,
                    ),
                  ),
                ),
                Divider(height: 4, color: colors.textPrimary.withValues(alpha: 0.06)),
                _ScopeSwitchRow(
                  label: 'can manage water target & meals',
                  value: s.canManageWaterSettings,
                  activeColor: colors.slateBlue,
                  onChanged: (v) => _updateScope(
                    link,
                    PartnerScopes(
                      canViewMeds: s.canViewMeds,
                      canManageMeds: s.canManageMeds,
                      canViewWater: s.canViewWater,
                      canManageWaterSettings: v,
                      canViewLogs: s.canViewLogs,
                      canLogOnBehalf: s.canLogOnBehalf,
                      canReceiveAlerts: s.canReceiveAlerts,
                    ),
                  ),
                ),
                Divider(height: 4, color: colors.textPrimary.withValues(alpha: 0.06)),
                _ScopeSwitchRow(
                  label: 'can log doses & water on behalf',
                  value: s.canLogOnBehalf,
                  activeColor: colors.sage,
                  onChanged: (v) => _updateScope(
                    link,
                    PartnerScopes(
                      canViewMeds: s.canViewMeds,
                      canManageMeds: s.canManageMeds,
                      canViewWater: s.canViewWater,
                      canManageWaterSettings: s.canManageWaterSettings,
                      canViewLogs: s.canViewLogs,
                      canLogOnBehalf: v,
                      canReceiveAlerts: s.canReceiveAlerts,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        Center(
          child: TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: colors.alertRed,
              minimumSize: const Size(48, 40),
            ),
            onPressed: () => _confirmAndRevoke(link),
            icon: const Icon(Icons.link_off_rounded, size: 17),
            label: Text(
              'revoke partner link',
              style: AppTypography.sans(
                fontWeight: FontWeight.w600,
                color: colors.alertRed,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLogsAndAuditTab(AppColorTokens colors, PartnerViewModel vm) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        Text(
          'audit trail (${vm.auditLogs.length})',
          style: AppTypography.sans(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        for (final entry in vm.auditLogs.take(30)) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              '${(entry['actor_display_name'] ?? 'user').toString().toLowerCase()} · ${entry['action']} ${entry['entity_type']}',
              style: AppTypography.bodySmall.copyWith(color: colors.textPrimary),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          'dose logs (${vm.partnerDoseLogs.length})',
          style: AppTypography.sans(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        for (final dl in vm.partnerDoseLogs.take(40)) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${dl.medicineName.toLowerCase()} · ${dl.dosage} ${dl.unit}',
                    style: AppTypography.bodySmall.copyWith(color: colors.textPrimary),
                  ),
                ),
                Text(
                  dl.action.toLowerCase(),
                  style: AppTypography.mono(
                    fontSize: 11,
                    color: dl.action.toLowerCase() == 'taken'
                        ? colors.sage
                        : colors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ScopeSwitchRow extends StatelessWidget {
  final String label;
  final String? subtitle;
  final bool value;
  final Color activeColor;
  final ValueChanged<bool> onChanged;

  const _ScopeSwitchRow({
    required this.label,
    this.subtitle,
    required this.value,
    required this.activeColor,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTypography.bodySmall.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: AppTypography.sans(
                      fontSize: 11,
                      color: colors.textTertiary,
                    ),
                  ),
              ],
            ),
          ),
          CompactSwitch(
            semanticLabel: label,
            value: value,
            activeTrackColor: activeColor,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _TabChip({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Expanded(
      child: FocusableSurface(
        semanticLabel: label,
        semanticSelected: active,
        shrinkWrap: false,
        haptic: SurfaceHaptic.selection,
        minHeight: 36,
        borderRadius: BorderRadius.circular(10),
        decoration: BoxDecoration(
          color: active ? colors.surfaceElevated : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        onTap: onTap,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: AppTypography.sans(
            fontSize: 11.5,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? colors.textPrimary : colors.textSecondary,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}
