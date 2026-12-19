/// Shared validation limits enforced across domain models, database restoration, and UI steppers.
class DomainBounds {
  const DomainBounds._();

  /// Supported medicine inventory bounds.
  static const int minStock = 0;
  static const int maxStock = 100000;
  static const int defaultRefillThreshold = 7;
  static const int defaultTotalQuantity = 30;

  /// Supported single hydration intake log bounds in milliliters.
  static const int minWaterLogMl = 1;
  static const int maxWaterLogMl = 5000;

  /// Supported user physiology & meal buffer bounds.
  static const double minBodyWeightKg = 30.0;
  static const double maxBodyWeightKg = 200.0;
  static const int minCalorieTarget = 1000;
  static const int maxCalorieTarget = 5000;
  static const int minPauseMinutes = 0;
  static const int maxPauseMinutes = 120;

  /// Supported daily hydration target bounds in milliliters.
  static const int minDailyTargetMl = 500;
  static const int maxDailyTargetMl = 6000;

  /// Allowed dose log actions in storage and backups.
  static const Set<String> validDoseActions = {'taken', 'snooze', 'skip'};

  /// Allowed physical activity tiers in user settings.
  static const Set<String> validActivityLevels = {'sedentary', 'moderate', 'intense'};

  /// Allowed theme modes in user settings.
  static const Set<String> validThemeModes = {'dark', 'light', 'system'};

  /// Validates and trims a required non-empty string field during deserialization.
  static String requireNonEmptyString(
    Map<String, dynamic> map,
    String key, {
    required String entityName,
  }) {
    final value = map[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('$entityName.$key must be a non-empty string');
    }
    return value.trim();
  }

  /// Parses an integer value from a dynamic map entry or throws [FormatException].
  static int requireInt(
    Map<String, dynamic> map,
    String key, {
    required String entityName,
  }) {
    final value = map[key];
    if (value is num && value.isFinite) {
      return value.toInt();
    }
    throw FormatException('$entityName.$key must be a finite number');
  }
}
