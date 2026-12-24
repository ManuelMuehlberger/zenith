/// The unit weights are shown and typed in.
enum Units {
  metric,
  imperial;

  /// Get the unit string for weight based on the current unit system
  String get weightUnit => this == Units.metric ? 'kg' : 'lbs';

  /// Parse a string to a Units enum
  static Units fromString(String value) {
    return Units.values.firstWhere(
      (unit) => unit.name == value,
      orElse: () => Units.metric, // Default to metric
    );
  }
}
