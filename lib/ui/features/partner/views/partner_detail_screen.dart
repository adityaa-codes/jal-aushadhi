import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../../../../domain/models/partner/hydration_profile.dart';
import '../../../../domain/models/partner/partner_link.dart';
import '../../../../domain/models/partner/partner_scopes.dart';
import '../../../../domain/utils/meal_anchor.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../view_models/partner_view_model.dart';
import 'dialogs/partner_hydration_form_modal.dart';
import 'dialogs/partner_medicine_form_modal.dart';
import 'widgets/partner_context_banner.dart';

/// Combined partner regimen, scopes/proposals, and logs/audit screen
/// designed from Stitch (`Partner Context Regimen View` + `Partner Proposals Permissions Logs`).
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

  Future<void> _updateScope(PartnerLink link, PartnerScopes next, {String? applyMode}) async {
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
      detail: 'disconnect ${link.peerDisplayName.toLowerCase()}? queued requests will stop with 410.',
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
          appBar: AppBar(
            backgroundColor: colors.background,
            elevation: 0,
            title: Text(
              '${link.peerDisplayName.toLowerCase()} · ${link.peerTimezoneId.toLowerCase()}',
              style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
            ),
          ),
          body: SafeArea(
            child: Column(
              children: [
                if (!isOwner)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    color: colors.alertAmberMuted,
                    child: Text(
                      link.scopes.canManageMeds || link.scopes.canLogOnBehalf
                          ? "managing ${link.peerDisplayName.toLowerCase()}'s regimen · ${link.peerTimezoneId.toLowerCase()}"
                          : "viewing ${link.peerDisplayName.toLowerCase()}'s regimen · ${link.peerTimezoneId.toLowerCase()}",
                      style: AppTypography.mono(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: colors.alertAmber,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      _TabChip(
                        label: 'regimen',
                        active: _tab == 0,
                        onTap: () => setState(() => _tab = 0),
                      ),
                      const SizedBox(width: 6),
                      _TabChip(
                        label: 'proposals (${proposals.where((p) => p.status == 'pending').length})',
                        active: _tab == 1,
                        onTap: () => setState(() => _tab = 1),
                      ),
                      const SizedBox(width: 6),
                      _TabChip(
                        label: 'logs & audit',
                        active: _tab == 2,
                        onTap: () => setState(() => _tab = 2),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: switch (_tab) {
                    0 => _buildRegimenTab(colors, vm, link, isOwner),
                    1 => _buildScopesAndProposalsTab(colors, vm, link, isOwner),
                    _ => _buildLogsAndAuditTab(colors, vm),
                  },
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
    final targetMl = profile?.toScheduleSettings().effectiveDailyTargetMl ?? 2500;
    final progress = targetMl > 0 ? (totalWaterMl / targetMl).clamp(0.0, 1.0) : 0.0;

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: [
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
              onPressed: () async {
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
                style: AppTypography.mono(fontSize: 12, color: colors.slateBlueLight),
              ),
            ),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 44),
                side: BorderSide(color: colors.sage),
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
              ),
              onPressed: () async {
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
                style: AppTypography.mono(fontSize: 12, color: colors.sageLight),
              ),
            ),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 44),
                side: BorderSide(color: colors.border),
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
              ),
              onPressed: () => vm.exportPartnerPdf(link),
              child: Text(
                'export partner pdf',
                style: AppTypography.mono(fontSize: 12, color: colors.textPrimary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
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
                'hydration schedule · $totalWaterMl / $targetMl ml',
                style: AppTypography.mono(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: colors.surfaceElevated,
                valueColor: AlwaysStoppedAnimation<Color>(colors.slateBlue),
              ),
              const SizedBox(height: 8),
              if (profile != null)
                Text(
                  _hydrationSubtitle(profile),
                  style: AppTypography.mono(fontSize: 11.5, color: colors.textSecondary),
                ),
              if (!isOwner && link.scopes.canManageWaterSettings) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 44),
                    side: BorderSide(color: colors.slateBlue),
                    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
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
                    style: AppTypography.mono(fontSize: 12, color: colors.slateBlueLight),
                  ),
                ),
              ],
              if (!isOwner && link.scopes.canLogOnBehalf) ...[
                const SizedBox(height: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.slateBlue,
                    foregroundColor: colors.onPrimary,
                    minimumSize: const Size(double.infinity, 48),
                    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                  ),
                  onPressed: () async {
                    final ok = await confirmPartnerAction(
                      context,
                      ownerName: link.peerDisplayName,
                      title: 'log 250 ml water',
                      actionLabel: 'log for ${link.peerDisplayName}',
                      detail: "add 250 ml to ${link.peerDisplayName.toLowerCase()}'s water log?",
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
                    style: AppTypography.mono(fontWeight: FontWeight.w700, color: colors.onPrimary),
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
              style: AppTypography.labelMono.copyWith(color: colors.textSecondary),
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
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.sageLight,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (vm.partnerMedicines.isEmpty)
          Text(
            'no synced medicines available.',
            style: AppTypography.mono(fontSize: 12.5, color: colors.textTertiary),
          ),
        for (final med in vm.partnerMedicines) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border.all(
                color: med.isCritical ? colors.alertRed : colors.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${med.name.toLowerCase()} ${med.dosage} ${med.unit.toLowerCase()}',
                  style: AppTypography.mono(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${med.scheduledTime} · ${med.frequency.toLowerCase()} · stock: ${med.currentStock}${med.isLowStock ? " (low)" : ""}',
                  style: AppTypography.mono(
                    fontSize: 11.5,
                    color: med.isLowStock ? colors.alertAmber : colors.textSecondary,
                  ),
                ),
                if (!isOwner && link.scopes.canManageMeds) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 40),
                            side: BorderSide(color: colors.border),
                            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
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
                            style: AppTypography.mono(fontSize: 11.5, color: colors.textPrimary),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 40),
                          side: BorderSide(color: colors.alertRed),
                          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                        ),
                        onPressed: () async {
                          final ok = await confirmPartnerAction(
                            context,
                            ownerName: link.peerDisplayName,
                            title: 'remove medicine',
                            actionLabel: link.applyMode == 'direct' ? 'remove' : 'propose remove',
                            detail: "remove ${med.name} from ${link.peerDisplayName.toLowerCase()}'s schedule?",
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
                          style: AppTypography.mono(fontSize: 11.5, color: colors.alertRed),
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
                      minimumSize: const Size(double.infinity, 44),
                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                    ),
                    onPressed: () async {
                      final ok = await confirmPartnerAction(
                        context,
                        ownerName: link.peerDisplayName,
                        title: 'mark dose taken',
                        actionLabel: 'mark taken',
                        detail: "mark ${med.name} ${med.dosage} ${med.unit} taken for ${link.peerDisplayName.toLowerCase()}?",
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
                      style: AppTypography.mono(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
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
    return 'wake ${profile.wakeTime} · sleep ${profile.sleepTime} · meal pause ${profile.pauseBeforeMealMinutes}m/${profile.pauseAfterMealMinutes}m · ${profile.timezoneId.toLowerCase()}';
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: [
        for (final p in vm.partnerProposals) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border.all(
                color: p.status == 'pending' ? colors.alertAmber : colors.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${p.proposerDisplayName.toLowerCase()} · ${p.action} ${p.entityType.replaceAll('_', ' ')}',
                  style: AppTypography.mono(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: p.status == 'pending' ? colors.alertAmber : colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'status: ${p.status.toLowerCase()}',
                  style: AppTypography.sans(fontSize: 11.5, color: colors.textTertiary),
                ),
                const SizedBox(height: 4),
                ..._formatProposalLines(p.payloadJson).map(
                  (line) => Text(
                    line,
                    style: AppTypography.mono(fontSize: 11.5, color: colors.textSecondary),
                  ),
                ),
                if (isOwner && p.status == 'pending') ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 44),
                            side: BorderSide(color: colors.alertRed),
                            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                          ),
                          onPressed: () => vm.decideProposal(
                            ownerUserId: link.ownerUserId,
                            proposalId: p.id,
                            decision: 'reject',
                          ),
                          child: Text('reject', style: AppTypography.mono(color: colors.alertRed)),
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
                          onPressed: () => vm.decideProposal(
                            ownerUserId: link.ownerUserId,
                            proposalId: p.id,
                            decision: 'approve',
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
                  ),
                ],
              ],
            ),
          ),
        ],
        if (isOwner) ...[
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border.all(color: colors.border),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  value: link.applyMode == 'direct',
                  activeThumbColor: colors.alertAmber,
                  title: Text(
                    'direct apply mode (off = propose & approve)',
                    style: AppTypography.mono(fontSize: 12.5, color: colors.textPrimary),
                  ),
                  onChanged: (v) => _updateScope(link, s, applyMode: v ? 'direct' : 'propose'),
                ),
                SwitchListTile(
                  value: s.canManageMeds,
                  activeThumbColor: colors.sage,
                  title: Text(
                    'can manage medicines',
                    style: AppTypography.mono(fontSize: 12.5, color: colors.textPrimary),
                  ),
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
                SwitchListTile(
                  value: s.canManageWaterSettings,
                  activeThumbColor: colors.slateBlue,
                  title: Text(
                    'can manage water target & meals',
                    style: AppTypography.mono(fontSize: 12.5, color: colors.textPrimary),
                  ),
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
                SwitchListTile(
                  value: s.canLogOnBehalf,
                  activeThumbColor: colors.sage,
                  title: Text(
                    'can log doses & water on behalf',
                    style: AppTypography.mono(fontSize: 12.5, color: colors.textPrimary),
                  ),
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
        const SizedBox(height: 20),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 48),
            side: BorderSide(color: colors.alertRed),
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          ),
          onPressed: () => _confirmAndRevoke(link),
          child: Text(
            'revoke partner link',
            style: AppTypography.mono(
              fontWeight: FontWeight.w700,
              color: colors.alertRed,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLogsAndAuditTab(AppColorTokens colors, PartnerViewModel vm) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: [
        Text(
          'audit trail (${vm.auditLogs.length})',
          style: AppTypography.labelMono.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: 6),
        for (final entry in vm.auditLogs.take(30)) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border.all(color: colors.border),
            ),
            child: Text(
              '${(entry['actor_display_name'] ?? 'user').toString().toLowerCase()} · ${entry['action']} ${entry['entity_type']}',
              style: AppTypography.mono(fontSize: 12, color: colors.textPrimary),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          'dose logs (${vm.partnerDoseLogs.length})',
          style: AppTypography.labelMono.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: 6),
        for (final dl in vm.partnerDoseLogs.take(40)) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              '${dl.medicineName.toLowerCase()} ${dl.dosage} ${dl.unit} · ${dl.action}',
              style: AppTypography.mono(fontSize: 12, color: colors.textSecondary),
            ),
          ),
        ],
      ],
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
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 42),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          decoration: BoxDecoration(
            color: active ? colors.textPrimary : colors.surface,
            border: Border.all(color: active ? colors.textPrimary : colors.border),
          ),
          child: Text(
            label,
            style: AppTypography.mono(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: active ? colors.onPrimary : colors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}
