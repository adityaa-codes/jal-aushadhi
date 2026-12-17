import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../../data/repositories/medicine_repository.dart';
import '../../../../data/services/biometric_service.dart';
import '../../../../data/services/clinical_report_service.dart';
import '../../../../data/services/notification_service.dart';
import '../../../../data/services/vibration_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/offline_badge.dart';
import '../../onboarding/view_models/onboarding_view_model.dart';
import '../../onboarding/views/onboarding_screen.dart';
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

  const SettingsScreen({
    super.key,
    required this.viewModel,
    this.dependencies,
    this.onVaultRestored,
    this.onVaultWiped,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  NotificationService get _notifications =>
      widget.dependencies?.notificationService ?? NotificationService.instance;
  VibrationService get _vibration =>
      widget.dependencies?.vibrationService ?? VibrationService.instance;
  BiometricService get _biometrics =>
      widget.dependencies?.biometricService ?? BiometricService.instance;
  MedicineRepository get _medRepo =>
      widget.dependencies?.medicineRepo ?? MedicineRepository();
  ClinicalReportService get _clinicalReport =>
      widget.dependencies?.clinicalReportService ?? ClinicalReportService.instance;

  @override
  void initState() {
    super.initState();
    widget.viewModel.loadSettings();
  }

  Future<void> _exportBackup(SettingsViewModel vm) async {
    unawaited(_vibration.selection());
    try {
      final export = await vm.exportBackupWithDetails();
      await Clipboard.setData(ClipboardData(text: export.jsonString));

      await _notifications.showVaultNotification(
        title: 'vault backup exported',
        body:
            'saved ${export.fileName} (${(export.byteLength / 1024).toStringAsFixed(1)} kb, ${export.medicineCount} meds, ${export.doseLogCount} doses, ${export.waterLogCount} water logs).',
      );

      if (mounted) {
        AppFeedback.showToast(
          context,
          'backup exported (${(export.byteLength / 1024).toStringAsFixed(1)} kb) & notification sent',
        );
        showExportCompleteDialog(context, export);
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.showToast(context, 'export error: $e');
      }
    }
  }

  void _openRestoreFlow(SettingsViewModel vm) {
    showRestoreBackupDialog(
      context,
      vibrationService: _vibration,
      onVerifiedPayload: (payload) {
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => RestoreProgressModal(
            viewModel: vm,
            payload: payload,
            notificationService: _notifications,
            vibrationService: _vibration,
            onVaultRestored: () {
              widget.onVaultRestored?.call();
            },
          ),
        );
      },
    );
  }

  Future<void> _exportDoctorPdf() async {
    try {
      final meds = await _medRepo.getMedicines();
      final doseLogs = await _medRepo.getAllDoseLogs();
      final adherence = await _medRepo.getWeeklyAdherence();
      if (!mounted) return;
      await _clinicalReport.previewOrPrintReport(
        medicines: meds,
        doseLogs: doseLogs,
        adherence: adherence,
        settings: widget.viewModel.settings,
      );
    } catch (e) {
      if (mounted) {
        AppFeedback.showToast(context, 'pdf export error: $e');
      }
    }
  }

  Future<void> _replayOnboarding(SettingsViewModel vm) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => OnboardingScreen(
          isReplay: true,
          dependencies: widget.dependencies,
          viewModel: OnboardingViewModel(
            initialSettings: vm.settings,
            settingsRepo: widget.dependencies?.settingsRepo,
            medicineRepo: widget.dependencies?.medicineRepo,
            notificationService: widget.dependencies?.notificationService,
            biometricService: widget.dependencies?.biometricService,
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
      listenable: Listenable.merge([widget.viewModel, ThemeController.instance]),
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
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
                                style: AppTypography.headlineMedium.copyWith(color: colors.textPrimary),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'offline vault',
                              style: AppTypography.labelMono.copyWith(color: colors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      OfflineBadge(text: 'offline', dotColor: colors.sage),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SettingsThemeSection(viewModel: vm),
                  const SizedBox(height: 14),
                  SettingsFormulaSection(viewModel: vm),
                  const SizedBox(height: 14),
                  SettingsCadenceSection(viewModel: vm),
                  const SizedBox(height: 14),
                  SettingsAlertsSection(
                    viewModel: vm,
                    notificationService: _notifications,
                    vibrationService: _vibration,
                    onOpenBatteryGuide: () => showBatteryOptimizationDialog(
                      context,
                      viewModel: vm,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SettingsClinicalReportSection(onExportPdf: _exportDoctorPdf),
                  const SizedBox(height: 14),
                  SettingsVaultSection(
                    viewModel: vm,
                    biometricService: _biometrics,
                    onExportBackup: () => _exportBackup(vm),
                    onRestoreBackup: () => _openRestoreFlow(vm),
                    onConfirmClear: () => showConfirmClearDialog(
                      context,
                      viewModel: vm,
                      biometricService: _biometrics,
                      onCleared: () {
                        if (!mounted) return;
                        ThemeController.instance.setMode(ThemeMode.system);
                        widget.onVaultWiped?.call();
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  SettingsAboutSection(
                    onShowLicenses: () => showSettingsLicensesPage(context),
                    onShowPrivacyPolicy: () => showPrivacyPolicyDialog(context),
                    onShowMedicalDisclaimer: () => showMedicalDisclaimerDialog(context),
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
