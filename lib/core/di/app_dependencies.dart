import '../../data/repositories/medicine_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/repositories/water_repository.dart';
import '../../data/services/backup_service.dart';
import '../../data/services/biometric_service.dart';
import '../../data/services/clinical_report_service.dart';
import '../../data/services/hydration_schedule_service.dart';
import '../../data/services/local_db_service.dart';
import '../../data/services/notification_service.dart';
import '../../data/services/vibration_service.dart';
import '../../data/services/widget_sync_service.dart';

/// Root dependency container constructed in main and threaded to screens and ViewModels.
class AppDependencies {
  final LocalDbService dbService;
  final HydrationScheduleService scheduleService;
  final VibrationService vibrationService;
  final BiometricService biometricService;
  final BackupService backupService;
  final ClinicalReportService clinicalReportService;
  late final WidgetSyncService widgetSyncService;
  late final NotificationService notificationService;
  late final MedicineRepository medicineRepo;
  late final WaterRepository waterRepo;
  late final SettingsRepository settingsRepo;

  AppDependencies({
    LocalDbService? dbService,
    HydrationScheduleService? scheduleService,
    VibrationService? vibrationService,
    BiometricService? biometricService,
    BackupService? backupService,
    ClinicalReportService? clinicalReportService,
    WidgetSyncService? widgetSyncService,
    NotificationService? notificationService,
    MedicineRepository? medicineRepo,
    WaterRepository? waterRepo,
    SettingsRepository? settingsRepo,
  })  : dbService = dbService ?? LocalDbService.instance,
        scheduleService = scheduleService ?? HydrationScheduleService.instance,
        vibrationService = vibrationService ?? VibrationService.instance,
        biometricService = biometricService ?? BiometricService.instance,
        backupService = backupService ?? BackupService(dbService: dbService ?? LocalDbService.instance),
        clinicalReportService = clinicalReportService ?? ClinicalReportService.instance {
    this.widgetSyncService = widgetSyncService ??
        WidgetSyncService(
          dbService: this.dbService,
          scheduleService: this.scheduleService,
        );
    this.waterRepo = waterRepo ?? WaterRepository(dbService: this.dbService);
    // NotificationService and MedicineRepository collaborate in both directions;
    // share the exact instances so background notifications use the same wiring.
    late final MedicineRepository wiredMedRepo;
    final wiredNotifications = notificationService ??
        NotificationService(
          dbService: this.dbService,
          scheduleService: this.scheduleService,
          vibrationService: this.vibrationService,
          widgetSyncService: this.widgetSyncService,
          waterRepo: this.waterRepo,
        );
    wiredMedRepo = medicineRepo ??
        MedicineRepository(
          dbService: this.dbService,
          notificationService: wiredNotifications,
          widgetSyncService: this.widgetSyncService,
        );
    this.notificationService = wiredNotifications;
    this.medicineRepo = wiredMedRepo;
    this.settingsRepo = settingsRepo ??
        SettingsRepository(
          dbService: this.dbService,
          medicineRepo: wiredMedRepo,
          backupService: this.backupService,
        );
  }

  factory AppDependencies.createDefault() => AppDependencies();
}
