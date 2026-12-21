import 'package:material_ui/material_ui.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/offline_badge.dart';
import '../../onboarding/view_models/onboarding_view_model.dart';
import '../../onboarding/views/onboarding_screen.dart';
import '../../partner/view_models/partner_view_model.dart';
import '../../partner/views/partner_hub_screen.dart';
import '../view_models/settings_view_model.dart';
import 'dialogs/legal_dialogs.dart';
import 'dialogs/restore_progress_modal.dart';
import 'dialogs/vault_dialogs.dart';
import 'widgets/settings_about_section.dart';
import 'widgets/settings_alerts_report_section.dart';
import 'widgets/settings_appearance_metrics_section.dart';
import 'widgets/settings_cadence_section.dart';
import 'widgets/settings_vault_section.dart';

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
      AppFeedback.showToast(
        context,
        'backup snapshot ready (${(export.byteLength / 1024).toStringAsFixed(1)} kb)',
      );
      showExportCompleteDialog(context, export, viewModel: vm);
    } catch (e) {
      if (mounted) {
        AppFeedback.showToast(context, 'export error: $e');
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
            onVaultRestored: () {
              widget.onVaultRestored?.call();
            },
          ),
        );
      },
    );
  }

  Future<void> _exportDoctorPdf(SettingsViewModel vm) async {
    final ok = await vm.exportDoctorPdf();
    if (!ok && mounted && vm.pdfExportError != null) {
      AppFeedback.showToast(context, 'pdf export error: ${vm.pdfExportError}');
    }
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
    return ListenableBuilder(
      listenable: Listenable.merge([widget.viewModel, _deps.themeController]),
      builder: (context, _) {
        final vm = widget.viewModel;
        final colors = AppColors.of(context);

        return Scaffold(
          body: SafeArea(
            child: RefreshIndicator(
              color: colors.slateBlue,
              backgroundColor: colors.surface,
              onRefresh: vm.loadSettings,
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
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
                            const SizedBox(height: 2),
                            Text(
                              'offline vault',
                              style: AppTypography.labelMono.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      OfflineBadge(text: 'offline', dotColor: colors.sage),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (vm.errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.alertRedMuted,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: colors.alertRed.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Text(
                        vm.errorMessage!,
                        style: AppTypography.mono(
                          fontSize: 12,
                          color: colors.alertRed,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  SettingsThemeSection(viewModel: vm),
                  const SizedBox(height: 14),
                  SettingsFormulaSection(viewModel: vm),
                  const SizedBox(height: 14),
                  SettingsCadenceSection(viewModel: vm),
                  const SizedBox(height: 14),
                  SettingsAlertsSection(
                    viewModel: vm,
                    onOpenBatteryGuide: () => showBatteryOptimizationDialog(
                      context,
                      viewModel: vm,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SettingsClinicalReportSection(
                    isExporting: vm.isExportingPdf,
                    onExportPdf: () => _exportDoctorPdf(vm),
                  ),
                  const SizedBox(height: 14),
                  _SettingsPartnerEntryCard(
                    onOpen: () async {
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
                  const SizedBox(height: 14),
                  SettingsVaultSection(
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
                  const SizedBox(height: 14),
                  SettingsAboutSection(
                    onShowLicenses: () => showSettingsLicensesPage(context),
                    onShowPrivacyPolicy: () =>
                        showPrivacyPolicyDialog(context, viewModel: vm),
                    onShowMedicalDisclaimer: () =>
                        showMedicalDisclaimerDialog(context),
                    onShowDeveloperContact: () => showDeveloperContactDialog(
                      context,
                      viewModel: vm,
                    ),
                    onReplayOnboarding: () => _replayOnboarding(vm),
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SettingsPartnerEntryCard extends StatelessWidget {
  final VoidCallback onOpen;

  const _SettingsPartnerEntryCard({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return InkWell(
      onTap: onOpen,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Icon(Icons.group_outlined, size: 20, color: colors.slateBlueLight),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'partner & online mode',
                    style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'opt-in sync, shared meds, water tracking & alerts (requires internet)',
                    style: AppTypography.mono(fontSize: 11.5, color: colors.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: colors.textSecondary),
          ],
        ),
      ),
    );
  }
}
