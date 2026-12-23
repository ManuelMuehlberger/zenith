import '../constants/app_constants.dart';

/// Weights are stored and calculated in kilograms. They are converted only
/// where they are shown or typed.
class UnitConverter {
  // policy: allow-public-api used by the upgrade that converts stored pounds.
  static const double kilogramsPerPound = 0.45359237;

  // policy: allow-public-api the display side of the stored kilograms.
  /// A stored weight in the user's unit.
  static double fromKg(double kg, Units units) =>
      units == Units.imperial ? kg / kilogramsPerPound : kg;

  // policy: allow-public-api the input side of the stored kilograms.
  /// A weight typed in the user's unit, as it is stored.
  static double toKg(double value, Units units) =>
      units == Units.imperial ? value * kilogramsPerPound : value;

  // Format a stored weight with the label of the user's unit
  static String formatWeight(
    double weightInKg,
    String units, {
    int decimals = 1,
  }) {
    final shown = fromKg(weightInKg, Units.fromString(units));
    return '${shown.toStringAsFixed(decimals)} ${getWeightUnit(units)}';
  }

  // Get the unit label for the current system
  static String getWeightUnit(String units) =>
      Units.fromString(units).weightUnit;
}
