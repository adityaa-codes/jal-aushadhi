import 'clock_time.dart';
import 'domain_bounds.dart';

class UserSettings {
  static const int minDailyTargetMl = DomainBounds.minDailyTargetMl;
  static const int maxDailyTargetMl = DomainBounds.maxDailyTargetMl;
  static const List<int> waterGoalPresetsMl = [1500, 2000, 2500, 3000, 3500];

  final int id;
  final double bodyWeightKg;
  final int calorieTarget;
  final String activityLevel; // 'sedentary', 'moderate', 'intense'
  final String wakeTime; // "07:00"
  final String sleepTime; // "23:00"
  final String breakfastTime; // "08:00"
  final String lunchTime; // "13:00"
  final String dinnerTime; // "20:00"
  final int pauseBeforeMealMinutes; // e.g. 30
  final int pauseAfterMealMinutes; // e.g. 45
  final int? customTargetWaterMl; // user override if set
  final bool soundEnabled;
  final bool hapticsEnabled;
  final String themeMode; // 'system', 'dark', or 'light'
  final bool biometricLockEnabled;
  final bool autoRescheduleOnBoot;
  final bool hasCompletedOnboarding;
  final int waterContainerSmallMl;
  final int waterContainerMediumMl;
  final int waterContainerLargeMl;
  final String primaryWaterContainer; // 'small', 'medium', 'large'
  final int partnerGraceMinutes;

  const UserSettings({
    this.id = 1,
    this.bodyWeightKg = 68.0,
    this.calorieTarget = 2100,
    this.activityLevel = 'moderate',
    this.wakeTime = '07:00',
    this.sleepTime = '23:00',
    this.breakfastTime = '08:00',
    this.lunchTime = '13:00',
    this.dinnerTime = '20:00',
    this.pauseBeforeMealMinutes = 30,
    this.pauseAfterMealMinutes = 45,
    this.customTargetWaterMl,
    this.soundEnabled = true,
    this.hapticsEnabled = true,
    this.themeMode = 'system',
    this.biometricLockEnabled = false,
    this.autoRescheduleOnBoot = true,
    this.hasCompletedOnboarding = false,
    this.waterContainerSmallMl = 150,
    this.waterContainerMediumMl = 250,
    this.waterContainerLargeMl = 500,
    this.primaryWaterContainer = 'medium',
    this.partnerGraceMinutes = 30,
  });

  /// computes daily water target based on weight and calorie intake
  int get computedDailyTargetMl {
    final baseFromWeight = (bodyWeightKg * 35);
    final metabolicFromCalories = ((calorieTarget / 100) * 15);
    final normalizedLevel = activityLevel.trim().toLowerCase();
    int activityBonus = 0;
    if (normalizedLevel == 'moderate') activityBonus = 200;
    if (normalizedLevel == 'intense') activityBonus = 450;
    
    final total = baseFromWeight + metabolicFromCalories + activityBonus;
    // round to nearest 50ml
    return ((total / 50).round() * 50);
  }

  /// Returns custom target if set, otherwise falls back to formula-computed target
  int get effectiveDailyTargetMl => customTargetWaterMl ?? computedDailyTargetMl;

  /// Volume in ml of the user's primary quick-log container.
  int get primaryWaterContainerMl => switch (primaryWaterContainer) {
        'small' => waterContainerSmallMl,
        'large' => waterContainerLargeMl,
        _ => waterContainerMediumMl,
      };

  /// Display name of the user's primary quick-log container.
  String get primaryWaterContainerLabel => switch (primaryWaterContainer) {
        'small' => 'mug',
        'large' => 'bottle',
        _ => 'glass',
      };

  UserSettings copyWith({
    int? id,
    double? bodyWeightKg,
    int? calorieTarget,
    String? activityLevel,
    String? wakeTime,
    String? sleepTime,
    String? breakfastTime,
    String? lunchTime,
    String? dinnerTime,
    int? pauseBeforeMealMinutes,
    int? pauseAfterMealMinutes,
    int? customTargetWaterMl,
    bool clearCustomTarget = false,
    bool? soundEnabled,
    bool? hapticsEnabled,
    String? themeMode,
    bool? biometricLockEnabled,
    bool? autoRescheduleOnBoot,
    bool? hasCompletedOnboarding,
    int? waterContainerSmallMl,
    int? waterContainerMediumMl,
    int? waterContainerLargeMl,
    String? primaryWaterContainer,
    int? partnerGraceMinutes,
  }) {
    return UserSettings(
      id: id ?? this.id,
      bodyWeightKg: bodyWeightKg ?? this.bodyWeightKg,
      calorieTarget: calorieTarget ?? this.calorieTarget,
      activityLevel: activityLevel ?? this.activityLevel,
      wakeTime: wakeTime ?? this.wakeTime,
      sleepTime: sleepTime ?? this.sleepTime,
      breakfastTime: breakfastTime ?? this.breakfastTime,
      lunchTime: lunchTime ?? this.lunchTime,
      dinnerTime: dinnerTime ?? this.dinnerTime,
      pauseBeforeMealMinutes: pauseBeforeMealMinutes ?? this.pauseBeforeMealMinutes,
      pauseAfterMealMinutes: pauseAfterMealMinutes ?? this.pauseAfterMealMinutes,
      customTargetWaterMl: clearCustomTarget ? null : (customTargetWaterMl ?? this.customTargetWaterMl),
      soundEnabled: soundEnabled ?? this.soundEnabled,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      themeMode: themeMode ?? this.themeMode,
      biometricLockEnabled: biometricLockEnabled ?? this.biometricLockEnabled,
      autoRescheduleOnBoot: autoRescheduleOnBoot ?? this.autoRescheduleOnBoot,
      hasCompletedOnboarding: hasCompletedOnboarding ?? this.hasCompletedOnboarding,
      waterContainerSmallMl: waterContainerSmallMl ?? this.waterContainerSmallMl,
      waterContainerMediumMl: waterContainerMediumMl ?? this.waterContainerMediumMl,
      waterContainerLargeMl: waterContainerLargeMl ?? this.waterContainerLargeMl,
      primaryWaterContainer: primaryWaterContainer ?? this.primaryWaterContainer,
      partnerGraceMinutes: partnerGraceMinutes ?? this.partnerGraceMinutes,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'bodyWeightKg': bodyWeightKg,
      'calorieTarget': calorieTarget,
      'activityLevel': activityLevel.toLowerCase(),
      'wakeTime': wakeTime,
      'sleepTime': sleepTime,
      'breakfastTime': breakfastTime,
      'lunchTime': lunchTime,
      'dinnerTime': dinnerTime,
      'pauseBeforeMealMinutes': pauseBeforeMealMinutes,
      'pauseAfterMealMinutes': pauseAfterMealMinutes,
      'customTargetWaterMl': customTargetWaterMl,
      'soundEnabled': soundEnabled ? 1 : 0,
      'hapticsEnabled': hapticsEnabled ? 1 : 0,
      'themeMode': themeMode,
      'biometricLockEnabled': biometricLockEnabled ? 1 : 0,
      'autoRescheduleOnBoot': autoRescheduleOnBoot ? 1 : 0,
      'hasCompletedOnboarding': hasCompletedOnboarding ? 1 : 0,
      'waterContainerSmallMl': waterContainerSmallMl,
      'waterContainerMediumMl': waterContainerMediumMl,
      'waterContainerLargeMl': waterContainerLargeMl,
      'primaryWaterContainer': primaryWaterContainer,
      'partnerGraceMinutes': partnerGraceMinutes,
    };
  }

  factory UserSettings.fromMap(Map<String, dynamic> map) {
    final rawWeight = map['bodyWeightKg'];
    final parsedWeight = (rawWeight is num && rawWeight.isFinite)
        ? rawWeight.toDouble()
        : 68.0;
    final rawCalories = map['calorieTarget'];
    final parsedCalories = (rawCalories is num && rawCalories.isFinite)
        ? rawCalories.toInt()
        : 2100;
    final rawActivity =
        ((map['activityLevel'] as String?) ?? 'moderate').trim().toLowerCase();
    final activityLevel = DomainBounds.validActivityLevels.contains(rawActivity)
        ? rawActivity
        : 'moderate';
    final rawTheme =
        ((map['themeMode'] as String?) ?? 'system').trim().toLowerCase();
    final themeMode =
        DomainBounds.validThemeModes.contains(rawTheme) ? rawTheme : 'system';
    final rawCustomTarget = map['customTargetWaterMl'];
    final int? customTarget = (rawCustomTarget is num && rawCustomTarget.isFinite)
        ? rawCustomTarget.toInt().clamp(minDailyTargetMl, maxDailyTargetMl)
        : null;

    return UserSettings(
      id: (map['id'] as num?)?.toInt() ?? 1,
      bodyWeightKg: parsedWeight.clamp(
        DomainBounds.minBodyWeightKg,
        DomainBounds.maxBodyWeightKg,
      ),
      calorieTarget: parsedCalories.clamp(
        DomainBounds.minCalorieTarget,
        DomainBounds.maxCalorieTarget,
      ),
      activityLevel: activityLevel,
      wakeTime: ClockTime.parse(
        (map['wakeTime'] as String?) ?? '07:00',
        fallback: const ClockTime(7, 0),
      ).format24h(),
      sleepTime: ClockTime.parse(
        (map['sleepTime'] as String?) ?? '23:00',
        fallback: const ClockTime(23, 0),
      ).format24h(),
      breakfastTime: ClockTime.parse(
        (map['breakfastTime'] as String?) ?? '08:00',
        fallback: const ClockTime(8, 0),
      ).format24h(),
      lunchTime: ClockTime.parse(
        (map['lunchTime'] as String?) ?? '13:00',
        fallback: const ClockTime(13, 0),
      ).format24h(),
      dinnerTime: ClockTime.parse(
        (map['dinnerTime'] as String?) ?? '20:00',
        fallback: const ClockTime(20, 0),
      ).format24h(),
      pauseBeforeMealMinutes: ((map['pauseBeforeMealMinutes'] as num?)?.toInt() ?? 30)
          .clamp(DomainBounds.minPauseMinutes, DomainBounds.maxPauseMinutes),
      pauseAfterMealMinutes: ((map['pauseAfterMealMinutes'] as num?)?.toInt() ?? 45)
          .clamp(DomainBounds.minPauseMinutes, DomainBounds.maxPauseMinutes),
      customTargetWaterMl: customTarget,
      soundEnabled: _parseFlag(map['soundEnabled'], defaultValue: true),
      hapticsEnabled: _parseFlag(map['hapticsEnabled'], defaultValue: true),
      themeMode: themeMode,
      biometricLockEnabled: _parseFlag(map['biometricLockEnabled'], defaultValue: false),
      autoRescheduleOnBoot: _parseFlag(map['autoRescheduleOnBoot'], defaultValue: true),
      hasCompletedOnboarding:
          _parseFlag(map['hasCompletedOnboarding'], defaultValue: false),
      waterContainerSmallMl:
          ((map['waterContainerSmallMl'] as num?)?.toInt() ?? 150)
              .clamp(50, 2000),
      waterContainerMediumMl:
          ((map['waterContainerMediumMl'] as num?)?.toInt() ?? 250)
              .clamp(50, 2000),
      waterContainerLargeMl:
          ((map['waterContainerLargeMl'] as num?)?.toInt() ?? 500)
              .clamp(50, 2000),
      primaryWaterContainer: switch ((map['primaryWaterContainer'] as String?)
          ?.trim()
          .toLowerCase()) {
        'small' => 'small',
        'large' => 'large',
        _ => 'medium',
      },
      partnerGraceMinutes:
          ((map['partnerGraceMinutes'] as num?)?.toInt() ?? 30).clamp(15, 180),
    );
  }

  static bool _parseFlag(Object? raw, {required bool defaultValue}) {
    return switch (raw) {
      final bool b => b,
      final num n => n.toInt() == 1,
      _ => defaultValue,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserSettings &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          bodyWeightKg == other.bodyWeightKg &&
          calorieTarget == other.calorieTarget &&
          activityLevel == other.activityLevel &&
          wakeTime == other.wakeTime &&
          sleepTime == other.sleepTime &&
          breakfastTime == other.breakfastTime &&
          lunchTime == other.lunchTime &&
          dinnerTime == other.dinnerTime &&
          pauseBeforeMealMinutes == other.pauseBeforeMealMinutes &&
          pauseAfterMealMinutes == other.pauseAfterMealMinutes &&
          customTargetWaterMl == other.customTargetWaterMl &&
          soundEnabled == other.soundEnabled &&
          hapticsEnabled == other.hapticsEnabled &&
          themeMode == other.themeMode &&
          biometricLockEnabled == other.biometricLockEnabled &&
          autoRescheduleOnBoot == other.autoRescheduleOnBoot &&
          hasCompletedOnboarding == other.hasCompletedOnboarding &&
          waterContainerSmallMl == other.waterContainerSmallMl &&
          waterContainerMediumMl == other.waterContainerMediumMl &&
          waterContainerLargeMl == other.waterContainerLargeMl &&
          primaryWaterContainer == other.primaryWaterContainer &&
          partnerGraceMinutes == other.partnerGraceMinutes;

  @override
  int get hashCode => Object.hashAll([
        id,
        bodyWeightKg,
        calorieTarget,
        activityLevel,
        wakeTime,
        sleepTime,
        breakfastTime,
        lunchTime,
        dinnerTime,
        pauseBeforeMealMinutes,
        pauseAfterMealMinutes,
        customTargetWaterMl,
        soundEnabled,
        hapticsEnabled,
        themeMode,
        biometricLockEnabled,
        autoRescheduleOnBoot,
        hasCompletedOnboarding,
        waterContainerSmallMl,
        waterContainerMediumMl,
        waterContainerLargeMl,
        primaryWaterContainer,
        partnerGraceMinutes,
      ]);

  @override
  String toString() {
    return 'UserSettings('
        'id: $id, '
        'bodyWeightKg: $bodyWeightKg, '
        'calorieTarget: $calorieTarget, '
        'activityLevel: $activityLevel, '
        'wakeTime: $wakeTime, '
        'sleepTime: $sleepTime, '
        'breakfastTime: $breakfastTime, '
        'lunchTime: $lunchTime, '
        'dinnerTime: $dinnerTime, '
        'pauseBeforeMealMinutes: $pauseBeforeMealMinutes, '
        'pauseAfterMealMinutes: $pauseAfterMealMinutes, '
        'customTargetWaterMl: $customTargetWaterMl, '
        'soundEnabled: $soundEnabled, '
        'hapticsEnabled: $hapticsEnabled, '
        'themeMode: $themeMode, '
        'biometricLockEnabled: $biometricLockEnabled, '
        'autoRescheduleOnBoot: $autoRescheduleOnBoot, '
        'hasCompletedOnboarding: $hasCompletedOnboarding'
        ')';
  }
}
