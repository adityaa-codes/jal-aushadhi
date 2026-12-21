import '../user_settings.dart';

/// Synced hydration physiology and circadian schedule decoupled from device-local prefs.
class HydrationProfile {
  final String ownerUserId;
  final double bodyWeightKg;
  final int calorieTarget;
  final String activityLevel;
  final String wakeTime;
  final String sleepTime;
  final String breakfastTime;
  final String lunchTime;
  final String dinnerTime;
  final int pauseBeforeMealMinutes;
  final int pauseAfterMealMinutes;
  final int? customTargetWaterMl;
  final String timezoneId;
  final int serverRev;
  final String lastModifiedByUserId;
  final int updatedAtMs;

  const HydrationProfile({
    required this.ownerUserId,
    required this.bodyWeightKg,
    required this.calorieTarget,
    required this.activityLevel,
    required this.wakeTime,
    required this.sleepTime,
    required this.breakfastTime,
    required this.lunchTime,
    required this.dinnerTime,
    this.pauseBeforeMealMinutes = 30,
    this.pauseAfterMealMinutes = 45,
    this.customTargetWaterMl,
    this.timezoneId = 'UTC',
    this.serverRev = 0,
    required this.lastModifiedByUserId,
    required this.updatedAtMs,
  });

  factory HydrationProfile.fromUserSettings(
    UserSettings settings, {
    required String ownerUserId,
    required String timezoneId,
    int serverRev = 0,
    int updatedAtMs = 0,
  }) {
    return HydrationProfile(
      ownerUserId: ownerUserId,
      bodyWeightKg: settings.bodyWeightKg,
      calorieTarget: settings.calorieTarget,
      activityLevel: settings.activityLevel,
      wakeTime: settings.wakeTime,
      sleepTime: settings.sleepTime,
      breakfastTime: settings.breakfastTime,
      lunchTime: settings.lunchTime,
      dinnerTime: settings.dinnerTime,
      pauseBeforeMealMinutes: settings.pauseBeforeMealMinutes,
      pauseAfterMealMinutes: settings.pauseAfterMealMinutes,
      customTargetWaterMl: settings.customTargetWaterMl,
      timezoneId: timezoneId,
      serverRev: serverRev,
      lastModifiedByUserId: ownerUserId,
      updatedAtMs: updatedAtMs,
    );
  }

  /// Projects this synced profile onto [UserSettings] for reuse with `HydrationScheduleService`.
  UserSettings toScheduleSettings([UserSettings localDefaults = const UserSettings()]) {
    return localDefaults.copyWith(
      bodyWeightKg: bodyWeightKg,
      calorieTarget: calorieTarget,
      activityLevel: activityLevel,
      wakeTime: wakeTime,
      sleepTime: sleepTime,
      breakfastTime: breakfastTime,
      lunchTime: lunchTime,
      dinnerTime: dinnerTime,
      pauseBeforeMealMinutes: pauseBeforeMealMinutes,
      pauseAfterMealMinutes: pauseAfterMealMinutes,
      customTargetWaterMl: customTargetWaterMl,
      clearCustomTarget: customTargetWaterMl == null,
    );
  }

  Map<String, dynamic> toApiJson({int? expectedRev}) => {
        'bodyWeightKg': bodyWeightKg,
        'calorieTarget': calorieTarget,
        'activityLevel': activityLevel,
        'wakeTime': wakeTime,
        'sleepTime': sleepTime,
        'breakfastTime': breakfastTime,
        'lunchTime': lunchTime,
        'dinnerTime': dinnerTime,
        'pauseBeforeMealMinutes': pauseBeforeMealMinutes,
        'pauseAfterMealMinutes': pauseAfterMealMinutes,
        'customTargetWaterMl': customTargetWaterMl,
        'timezoneId': timezoneId,
        'expectedRev': ?expectedRev,
      };

  Map<String, dynamic> toDbMap({required String linkId}) => {
        'ownerUserId': ownerUserId,
        'linkId': linkId,
        'bodyWeightKg': bodyWeightKg,
        'calorieTarget': calorieTarget,
        'activityLevel': activityLevel,
        'wakeTime': wakeTime,
        'sleepTime': sleepTime,
        'breakfastTime': breakfastTime,
        'lunchTime': lunchTime,
        'dinnerTime': dinnerTime,
        'pauseBeforeMealMinutes': pauseBeforeMealMinutes,
        'pauseAfterMealMinutes': pauseAfterMealMinutes,
        'customTargetWaterMl': customTargetWaterMl,
        'timezoneId': timezoneId,
        'serverRev': serverRev,
        'lastModifiedByUserId': lastModifiedByUserId,
        'updatedAtMs': updatedAtMs,
      };

  factory HydrationProfile.fromDbOrApiMap(Map<String, dynamic> map) {
    return HydrationProfile(
      ownerUserId: (map['ownerUserId'] ?? map['owner_user_id']) as String,
      bodyWeightKg: ((map['bodyWeightKg'] ?? map['body_weight_kg']) as num).toDouble(),
      calorieTarget: ((map['calorieTarget'] ?? map['calorie_target']) as num).toInt(),
      activityLevel: (map['activityLevel'] ?? map['activity_level']) as String,
      wakeTime: (map['wakeTime'] ?? map['wake_time']) as String,
      sleepTime: (map['sleepTime'] ?? map['sleep_time']) as String,
      breakfastTime: (map['breakfastTime'] ?? map['breakfast_time']) as String,
      lunchTime: (map['lunchTime'] ?? map['lunch_time']) as String,
      dinnerTime: (map['dinnerTime'] ?? map['dinner_time']) as String,
      pauseBeforeMealMinutes:
          ((map['pauseBeforeMealMinutes'] ?? map['pause_before_meal_minutes']) as num?)?.toInt() ?? 30,
      pauseAfterMealMinutes:
          ((map['pauseAfterMealMinutes'] ?? map['pause_after_meal_minutes']) as num?)?.toInt() ?? 45,
      customTargetWaterMl:
          ((map['customTargetWaterMl'] ?? map['custom_target_water_ml']) as num?)?.toInt(),
      timezoneId: ((map['timezoneId'] ?? map['timezone_id']) as String?) ?? 'UTC',
      serverRev: ((map['serverRev'] ?? map['server_rev']) as num?)?.toInt() ?? 0,
      lastModifiedByUserId:
          ((map['lastModifiedByUserId'] ?? map['last_modified_by_user_id']) as String?) ?? '',
      updatedAtMs: ((map['updatedAtMs'] ?? map['updated_at_ms']) as num?)?.toInt() ?? 0,
    );
  }
}
