import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/constants/app_constants.dart';

void main() {
  group('Units', () {
    test('weightUnit returns correct values', () {
      expect(Units.metric.weightUnit, 'kg');
      expect(Units.imperial.weightUnit, 'lbs');
    });

    test('fromString returns correct values', () {
      expect(Units.fromString('metric'), Units.metric);
      expect(Units.fromString('imperial'), Units.imperial);
    });

    test('fromString returns default for invalid input', () {
      expect(Units.fromString('invalid'), Units.metric);
      expect(Units.fromString(''), Units.metric);
      expect(Units.fromString('Metric'), Units.metric);
    });

    test('all expected units are present', () {
      expect(Units.values, contains(Units.metric));
      expect(Units.values, contains(Units.imperial));
      expect(Units.values.length, 2);
    });
  });
}
