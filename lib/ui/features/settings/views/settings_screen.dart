import 'package:material_ui/material_ui.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/compact_switch.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../../../core/widgets/icon_tile_badge.dart';
import '../../onboarding/view_models/onboarding_view_model.dart';
import '../../onboarding/views/onboarding_screen.dart';
import '../../partner/view_models/partner_view_model.dart';
import '../../partner/views/partner_hub_screen.dart';
import '../view_models/settings_view_model.dart';
import 'backups_privacy_screen.dart';
import 'dialogs/legal_dialogs.dart';
import 'dialogs/restore_progress_modal.dart';
import 'dialogs/vault_dialogs.dart';
import 'reminders_sound_screen.dart';

/// Lean v2 `settings` hub: 4 icon rows, inline `app lock` switch, inline theme pill,
/// `about & safety` with `load sample data`, and quiet local-storage footer.
class SettingsScreen extends StatefulWidget {
  final SettingsViewModel viewModel;
  final AppDependencies? dependencies;
  final VoidCallback? onVaultRestored;
  final VoidCallback? onVaultWiped;
  final PartnerViewModel? partnerVm;

  const SettingsScreen({
    super.key,
    required this.viewModel,
    this.dependencies,
    this.onVaultRestored,
    this.onVaultWiped,
    this.partnerVm,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final AppDependencies _deps =
      widget.dependencies ?? AppDependencies.legacyBridge();

  @override
  void initState() {
    super.initState();
    if (!widget.viewModel.hasLoaded && !widget.viewModel.isLoading) {
      widget.viewModel.loadSettings();
    }
  }

  Future<void> _exportBackup(SettingsViewModel vm) async {
    try {
      final export = await vm.exportBackupWithDetails();
      if (export == null || !mounted) return;
      showExportCompleteDialog(context, export, viewModel: vm);
    } catch (e) {
      if (mounted) {
        AppFeedback.showToast(context, 'could not export backup');
      }
    }
  }

  void _openRestoreFlow(SettingsViewModel vm) {
    showRestoreBackupDialog(
      context,
      viewModel: vm,
      onVerifiedPayload: (payload) {
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => RestoreProgressModal(
            viewModel: vm,
            payload: payload,
            onVaultRestored: () => widget.onVaultRestored?.call(),
          ),
        );
      },
    );
  }

  Future<void> _replayOnboarding(SettingsViewModel vm) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => OnboardingScreen(
          isReplay: true,
          dependencies: _deps,
          viewModel: OnboardingViewModel(
            dependencies: _deps,
            initialSettings: vm.settings,
          ),
        ),
      ),
    );
    if (mounted) {
      await vm.loadSettings();
      widget.onVaultRestored?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final listenable = widget.partnerVm != null
        ? Listenable.merge([widget.viewModel, _deps.themeController, widget.partnerVm!])
        : Listenable.merge([widget.viewModel, _deps.themeController]);

    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        final vm = widget.viewModel;
        final colors = AppColors.of(context);
        final partnerActive =
            (widget.partnerVm?.syncState.isOnlineMode ?? false) ||
                (widget.partnerVm?.activeLinkCount ?? 0) > 0;

        return Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'settings',
                    style: AppTypography.headlineMedium.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                // Inline dark / light / system theme pill.
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      _ThemeOption(
                        icon: Icons.dark_mode_rounded,
                        label: 'dark',
                        selected: _deps.themeController.themeModeName == 'dark',
                        onTap: () => vm.setThemeMode('dark'),
                      ),
                      _ThemeOption(
                        icon: Icons.light_mode_rounded,
                        label: 'light',
                        selected: _deps.themeController.themeModeName == 'light',
                        onTap: () => vm.setThemeMode('light'),
                      ),
                      _ThemeOption(
                        icon: Icons.brightness_auto_rounded,
                        label: 'system',
                        selected: _deps.themeController.themeModeName == 'system',
                        onTap: () => vm.setThemeMode('system'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                // Primary 4-row lean settings hub.
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      _HubRow(
                        icon: Icons.notifications_none_rounded,
                        color: colors.alertAmber,
                        title: 'reminders & sound',
                        onTap: () => Navigator.push<void>(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => RemindersSoundScreen(viewModel: vm),
                          ),
                        ),
                      ),
                      _rowDivider(colors),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            IconTileBadge(
                              icon: Icons.lock_outline_rounded,
                              color: colors.sage,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'app lock',
                                style: AppTypography.bodyMedium.copyWith(
                                  color: colors.textPrimary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            CompactSwitch(
                              semanticLabel: 'toggle app lock',
                              value: vm.settings.biometricLockEnabled,
                              activeTrackColor: colors.sage,
                              onChanged: (next) async {
                                final res = await vm.toggleBiometricLock(next);
                                if (!res.ok && context.mounted && res.message != null) {
                                  AppFeedback.showToast(context, res.message!);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                      _rowDivider(colors),
                      _HubRow(
                        icon: Icons.cloud_off_rounded,
                        color: colors.slateBlue,
                        title: 'backups & data',
                        onTap: () => Navigator.push<void>(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => BackupsPrivacyScreen(
                              viewModel: vm,
                              onExportBackup: () => _exportBackup(vm),
                              onRestoreBackup: () => _openRestoreFlow(vm),
                              onConfirmClear: () => showConfirmClearDialog(
                                context,
                                viewModel: vm,
                                onCleared: () {
                                  if (!mounted) return;
                                  widget.onVaultWiped?.call();
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                      _rowDivider(colors),
                      _HubRow(
                        icon: Icons.group_outlined,
                        color: colors.slateBlue,
                        title: 'partner sharing',
                        trailingText: partnerActive ? 'on' : 'off',
                        onTap: () async {
                          final pVm = widget.partnerVm ??
                              PartnerViewModel(dependencies: _deps);
                          await Navigator.push<void>(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => PartnerHubScreen(viewModel: pVm),
                            ),
                          );
                          if (mounted && widget.partnerVm != null) {
                            await widget.partnerVm!.loadLocalState();
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                // About & safety.
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(2, 8, 2, 4),
                        child: Text(
                          'about & safety',
                          style: AppTypography.sans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: colors.textTertiary,
                          ),
                        ),
                      ),
                      _CompactLinkRow(
                        icon: Icons.science_outlined,
                        label: 'load sample data',
                        onTap: () async {
                          await vm.loadSampleData();
                          if (!context.mounted) return;
                          widget.onVaultRestored?.call();
                          AppFeedback.show(
                            context,
                            message: 'sample data loaded',
                            icon: Icons.check_rounded,
                            accentColor: colors.sage,
                          );
                        },
                      ),
                      _CompactLinkRow(
                        icon: Icons.auto_awesome_outlined,
                        label: 'setup guide',
                        onTap: () => _replayOnboarding(vm),
                      ),
                      _CompactLinkRow(
                        icon: Icons.privacy_tip_outlined,
                        label: 'privacy',
                        onTap: () => showPrivacyPolicyDialog(context, viewModel: vm),
                      ),
                      _CompactLinkRow(
                        icon: Icons.medical_information_outlined,
                        label: 'medical notice',
                        onTap: () => showMedicalDisclaimerDialog(context),
                      ),
                      _CompactLinkRow(
                        icon: Icons.mail_outline_rounded,
                        label: 'contact',
                        onTap: () => showDeveloperContactDialog(context, viewModel: vm),
                      ),
                      _CompactLinkRow(
                        icon: Icons.article_outlined,
                        label: 'licenses',
                        onTap: () => showSettingsLicensesPage(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Center(
                  child: Text(
                    'jal aushadhi · stored on this phone',
                    style: AppTypography.mono(
                      fontSize: 11,
                      color: colors.textTertiary,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _rowDivider(AppColorTokens colors) => Divider(
        height: 4,
        color: colors.textPrimary.withValues(alpha: 0.06),
      );
}

class _ThemeOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeOption({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isLargeText = MediaQuery.textScalerOf(context).scale(1.0) > 1.3;
    return Expanded(
      child: FocusableSurface(
        semanticLabel: '$label theme',
        semanticSelected: selected,
        shrinkWrap: false,
        haptic: SurfaceHaptic.selection,
        minHeight: 36,
        borderRadius: BorderRadius.circular(10),
        decoration: BoxDecoration(
          color: selected ? colors.surfaceElevated : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        onTap: onTap,
        child: isLargeText
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 14,
                    color: selected ? colors.slateBlue : colors.textTertiary,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.sans(
                      fontSize: 11.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? colors.textPrimary : colors.textSecondary,
                    ),
                  ),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 14,
                    color: selected ? colors.slateBlue : colors.textTertiary,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.sans(
                        fontSize: 12,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        color: selected ? colors.textPrimary : colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _HubRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? trailingText;
  final VoidCallback onTap;

  const _HubRow({
    required this.icon,
    required this.color,
    required this.title,
    this.trailingText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return FocusableSurface(
      semanticLabel: title,
      shrinkWrap: false,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          IconTileBadge(icon: icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: AppTypography.bodyMedium.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (trailingText != null) ...[
            Text(
              trailingText!,
              style: AppTypography.mono(
                fontSize: 11,
                color: colors.textTertiary,
              ),
            ),
            const SizedBox(width: 4),
          ],
          Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: colors.textTertiary,
          ),
        ],
      ),
    );
  }
}

class _CompactLinkRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _CompactLinkRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return FocusableSurface(
      semanticLabel: label,
      shrinkWrap: false,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
      child: Row(
        children: [
          Icon(icon, size: 17, color: colors.textTertiary),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodyMedium.copyWith(color: colors.textPrimary),
            ),
          ),
          Icon(Icons.chevron_right_rounded, size: 17, color: colors.textTertiary),
        ],
      ),
    );
  }
}
