import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/constants/app_constants.dart';
import 'package:zenith/utils/unit_converter.dart';

void main() {
  test('stored kilograms are shown in the unit of the user', () {
    expect(UnitConverter.formatWeight(72.456, 'metric'), '72.5 kg');
    expect(
      UnitConverter.formatWeight(72.456, 'metric', decimals: 2),
      '72.46 kg',
    );
    expect(UnitConverter.formatWeight(100, 'imperial'), '220.5 lbs');
    expect(UnitConverter.formatWeight(80, 'unknown', decimals: 0), '80 kg');
    expect(UnitConverter.getWeightUnit('imperial'), 'lbs');
  });

  test('typed pounds survive being stored and shown again', () {
    for (var tenths = 0; tenths <= 9999; tenths++) {
      final typed = tenths / 10;
      final stored = UnitConverter.toKg(typed, Units.imperial);
      expect(
        UnitConverter.fromKg(stored, Units.imperial).toStringAsFixed(1),
        typed.toStringAsFixed(1),
      );
    }
    expect(UnitConverter.toKg(100, Units.imperial), 45.359237);
    expect(UnitConverter.toKg(100, Units.metric), 100);
  });
}
