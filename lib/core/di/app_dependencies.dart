import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../data/repositories/medicine_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/repositories/water_repository.dart';
import '../../data/services/backup_service.dart';
import '../../data/services/biometric_service.dart';
import '../../data/services/clinical_report_service.dart';
import '../../data/services/hydration_schedule_service.dart';
import '../../data/services/local_db_service.dart';
import '../../data/services/notification_service.dart';
import '../constants/app_metadata.dart';
import '../platform/runtime_platform.dart';
import '../../data/services/partner/auth_token_store.dart';
import '../../data/services/partner/fcm_push_transport.dart';
import '../../data/services/partner/partner_api_client.dart';
import '../../data/services/partner/partner_http_transport.dart';
import '../../data/services/partner/partner_notification_dispatcher.dart';
import '../../data/services/partner/partner_push_coordinator.dart';
import '../../data/services/partner/partner_push_transport.dart';
import '../../data/services/partner/secure_auth_token_store.dart';
import '../../data/services/partner/sync_engine.dart';
import '../../data/services/vibration_service.dart';
import '../../data/services/widget_sync_service.dart';
import '../../domain/models/medicine.dart';
import '../../domain/use_cases/log_dose_use_case.dart';
import '../../domain/use_cases/log_water_use_case.dart';
import '../../domain/use_cases/manage_medicine_use_case.dart';
import '../../domain/use_cases/undo_dose_use_case.dart';
import '../../domain/use_cases/update_settings_use_case.dart';
import '../../ui/core/theme/theme_controller.dart';

/// Root dependency composition graph threaded through app launch, entrypoints, and screens.
class AppDependencies {
  final LocalDbService dbService;
  final HydrationScheduleService scheduleService;
  final VibrationService vibrationService;
  final BiometricService biometricService;
  final ClinicalReportService clinicalReportService;
  final BackupService backupService;
  final ThemeController themeController;
  late final WidgetSyncService widgetSyncService;
  late final NotificationService notificationService;
  late final MedicineRepository medicineRepo;
  late final WaterRepository waterRepo;
  late final SettingsRepository settingsRepo;
  late final LogDoseUseCase logDoseUseCase;
  late final UndoDoseUseCase undoDoseUseCase;
  late final ManageMedicineUseCase manageMedicineUseCase;
  late final LogWaterUseCase logWaterUseCase;
  late final UpdateSettingsUseCase updateSettingsUseCase;
  late final AuthTokenStore authTokenStore;
  late final PartnerHttpTransport partnerHttpTransport;
  late final PartnerPushTransport partnerPushTransport;
  late final PartnerNotificationDispatcher partnerNotificationDispatcher;
  late final PartnerApiClient partnerApiClient;
  late final SyncEngine syncEngine;
  late final PartnerPushCoordinator partnerPushCoordinator;

  AppDependencies._({
    required this.dbService,
    required this.scheduleService,
    required this.vibrationService,
    required this.biometricService,
    required this.clinicalReportService,
    required this.backupService,
    required this.themeController,
    WidgetSyncService? widgetSyncService,
    NotificationService? notificationService,
    FlutterLocalNotificationsPlugin? notificationsPlugin,
    bool? notificationTestOverride,
    bool? widgetTestOverride,
    MedicineRepository? medicineRepo,
    WaterRepository? waterRepo,
    SettingsRepository? settingsRepo,
    AuthTokenStore? authTokenStore,
    PartnerHttpTransport? partnerHttpTransport,
    PartnerPushTransport? partnerPushTransport,
    PartnerNotificationDispatcher? partnerNotificationDispatcher,
    PartnerApiClient? partnerApiClient,
    SyncEngine? syncEngine,
    PartnerPushCoordinator? partnerPushCoordinator,
    String? partnerApiBaseUrl,
  }) {
    this.widgetSyncService = widgetSyncService ??
        WidgetSyncService(
          dbService: dbService,
          scheduleService: scheduleService,
          isTestOverride: widgetTestOverride,
        );
    this.waterRepo = waterRepo ?? WaterRepository(dbService: dbService);

    late final MedicineRepository wiredMedRepo;
    final wiredNotifications = notificationService ??
        NotificationService(
          plugin: notificationsPlugin,
          dbService: dbService,
          scheduleService: scheduleService,
          vibrationService: vibrationService,
          widgetSyncService: this.widgetSyncService,
          waterRepo: this.waterRepo,
          onDoseAction: (Medicine med, String targetAction, {int snoozeMinutes = 30}) =>
              wiredMedRepo.toggleDose(med, targetAction, snoozeMinutes: snoozeMinutes),
          onRefillStock: (Medicine med) =>
              wiredMedRepo.refillStock(med, med.effectiveRefillSize),
          isTestOverride: notificationTestOverride,
        );
    wiredMedRepo = medicineRepo ??
        MedicineRepository(
          dbService: dbService,
          notificationService: wiredNotifications,
          widgetSyncService: this.widgetSyncService,
        );

    this.notificationService = wiredNotifications;
    this.medicineRepo = wiredMedRepo;
    this.settingsRepo = settingsRepo ??
        SettingsRepository(
          dbService: dbService,
          medicineRepo: wiredMedRepo,
          backupService: backupService,
        );
    logDoseUseCase = LogDoseUseCase(medRepo: this.medicineRepo);
    undoDoseUseCase = UndoDoseUseCase(medRepo: this.medicineRepo);
    manageMedicineUseCase = ManageMedicineUseCase(
      medRepo: this.medicineRepo,
      settingsRepo: this.settingsRepo,
      notificationService: this.notificationService,
    );
    logWaterUseCase = LogWaterUseCase(
      waterRepo: this.waterRepo,
      settingsRepo: this.settingsRepo,
      notificationService: this.notificationService,
      widgetSyncService: this.widgetSyncService,
    );
    updateSettingsUseCase = UpdateSettingsUseCase(
      settingsRepo: this.settingsRepo,
      medRepo: this.medicineRepo,
      notificationService: this.notificationService,
      widgetSyncService: this.widgetSyncService,
    );
    this.authTokenStore = authTokenStore ??
        (RuntimePlatform.isTestEnvironment
            ? InMemoryAuthTokenStore()
            : SecureAuthTokenStore());
    this.partnerHttpTransport = partnerHttpTransport ?? const IoPartnerHttpTransport();
    this.partnerPushTransport = partnerPushTransport ??
        (!AppMetadata.isOfflineOnly &&
                !RuntimePlatform.isTestEnvironment &&
                RuntimePlatform.isAndroid
            ? FcmPushTransport()
            : const NoopPushTransport());
    this.partnerNotificationDispatcher = partnerNotificationDispatcher ??
        PartnerNotificationDispatcher(plugin: this.notificationService.plugin);
    this.partnerApiClient = partnerApiClient ??
        PartnerApiClient(
          baseUrl: partnerApiBaseUrl ?? PartnerApiClient.defaultProductionBaseUrl,
          tokenStore: this.authTokenStore,
          transport: this.partnerHttpTransport,
          onDiagnostic: (category, statusCode, summary) =>
              dbService.syncDao.appendDiagnostic(
                category: category,
                statusCode: statusCode,
                summary: summary,
              ),
        );
    this.syncEngine = syncEngine ??
        SyncEngine(
          dbService: dbService,
          apiClient: this.partnerApiClient,
          tokenStore: this.authTokenStore,
        );
    this.partnerPushCoordinator = partnerPushCoordinator ??
        PartnerPushCoordinator(
          dbService: dbService,
          settingsRepo: this.settingsRepo,
          apiClient: this.partnerApiClient,
          syncEngine: this.syncEngine,
          pushTransport: this.partnerPushTransport,
          notificationDispatcher: this.partnerNotificationDispatcher,
        );
  }

  /// Creates an isolated production dependency graph owning its own database handle.
  factory AppDependencies.createDefault({
    String? dbPathOverride,
    LocalDbService? dbService,
    HydrationScheduleService? scheduleService,
    VibrationService? vibrationService,
    BiometricService? biometricService,
    ClinicalReportService? clinicalReportService,
    BackupService? backupService,
    ThemeController? themeController,
    WidgetSyncService? widgetSyncService,
    NotificationService? notificationService,
    FlutterLocalNotificationsPlugin? notificationsPlugin,
    bool? notificationTestOverride,
    bool? widgetTestOverride,
    MedicineRepository? medicineRepo,
    WaterRepository? waterRepo,
    SettingsRepository? settingsRepo,
    AuthTokenStore? authTokenStore,
    PartnerHttpTransport? partnerHttpTransport,
    PartnerPushTransport? partnerPushTransport,
    PartnerNotificationDispatcher? partnerNotificationDispatcher,
    PartnerApiClient? partnerApiClient,
    SyncEngine? syncEngine,
    PartnerPushCoordinator? partnerPushCoordinator,
    String? partnerApiBaseUrl,
  }) {
    final resolvedDb = dbService ?? LocalDbService(dbPathOverride: dbPathOverride);
    final resolvedSchedule = scheduleService ?? HydrationScheduleService();
    final resolvedVibration = vibrationService ?? VibrationService();
    final resolvedBiometrics = biometricService ?? BiometricService();
    final resolvedClinicalReport = clinicalReportService ?? ClinicalReportService();
    final resolvedBackup = backupService ?? BackupService(dbService: resolvedDb);
    final resolvedTheme = themeController ?? ThemeController.instance;

    return AppDependencies._(
      dbService: resolvedDb,
      scheduleService: resolvedSchedule,
      vibrationService: resolvedVibration,
      biometricService: resolvedBiometrics,
      clinicalReportService: resolvedClinicalReport,
      backupService: resolvedBackup,
      themeController: resolvedTheme,
      widgetSyncService: widgetSyncService,
      notificationService: notificationService,
      notificationsPlugin: notificationsPlugin,
      notificationTestOverride: notificationTestOverride,
      widgetTestOverride: widgetTestOverride,
      medicineRepo: medicineRepo,
      waterRepo: waterRepo,
      settingsRepo: settingsRepo,
      authTokenStore: authTokenStore,
      partnerHttpTransport: partnerHttpTransport,
      partnerPushTransport: partnerPushTransport,
      partnerNotificationDispatcher: partnerNotificationDispatcher,
      partnerApiClient: partnerApiClient,
      syncEngine: syncEngine,
      partnerPushCoordinator: partnerPushCoordinator,
      partnerApiBaseUrl: partnerApiBaseUrl,
    );
  }

  /// Temporary compatibility bridge bound to shared globals for legacy widget tests.
  ///
  /// Scheduled for removal once Phase 7 converts all tests to isolated `AppDependencies`.
  factory AppDependencies.legacyBridge() {
    return AppDependencies.createDefault(
      dbService: LocalDbService.instance,
      scheduleService: HydrationScheduleService.instance,
      vibrationService: VibrationService.instance,
      biometricService: BiometricService.instance,
      clinicalReportService: ClinicalReportService.instance,
      themeController: ThemeController.instance,
    );
  }
}
