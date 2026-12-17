class UserSettings {
  static const int minDailyTargetMl = 500;
  static const int maxDailyTargetMl = 6000;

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
  final String themeMode; // 'dark' or 'light'
  final bool biometricLockEnabled;
  final bool autoRescheduleOnBoot;
  final bool hasCompletedOnboarding;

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
    this.themeMode = 'dark',
    this.biometricLockEnabled = false,
    this.autoRescheduleOnBoot = true,
    this.hasCompletedOnboarding = false,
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
    };
  }

  factory UserSettings.fromMap(Map<String, dynamic> map) {
    return UserSettings(
      id: (map['id'] as num?)?.toInt() ?? 1,
      bodyWeightKg: (map['bodyWeightKg'] as num?)?.toDouble() ?? 68.0,
      calorieTarget: (map['calorieTarget'] as num?)?.toInt() ?? 2100,
      activityLevel: ((map['activityLevel'] as String?) ?? 'moderate').toLowerCase(),
      wakeTime: (map['wakeTime'] as String?) ?? '07:00',
      sleepTime: (map['sleepTime'] as String?) ?? '23:00',
      breakfastTime: (map['breakfastTime'] as String?) ?? '08:00',
      lunchTime: (map['lunchTime'] as String?) ?? '13:00',
      dinnerTime: (map['dinnerTime'] as String?) ?? '20:00',
      pauseBeforeMealMinutes: (map['pauseBeforeMealMinutes'] as num?)?.toInt() ?? 30,
      pauseAfterMealMinutes: (map['pauseAfterMealMinutes'] as num?)?.toInt() ?? 45,
      customTargetWaterMl: (map['customTargetWaterMl'] as num?)?.toInt(),
      soundEnabled: (map['soundEnabled'] as int? ?? 1) == 1,
      hapticsEnabled: (map['hapticsEnabled'] as int? ?? 1) == 1,
      themeMode: (map['themeMode'] as String?) ?? 'dark',
      biometricLockEnabled: (map['biometricLockEnabled'] as int? ?? 0) == 1,
      autoRescheduleOnBoot: (map['autoRescheduleOnBoot'] as int? ?? 1) == 1,
      hasCompletedOnboarding: (map['hasCompletedOnboarding'] as int? ?? 0) == 1,
    );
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
          hasCompletedOnboarding == other.hasCompletedOnboarding;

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
