import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/calculations_volume.dart';
import 'package:zenith/domain/insights.dart';

void main() {
  final today = DateTime(2026, 12, 22);
  const frame = Timeframe.days7;

  test('volume is not calculated yet', () {
    expect(
      () => volumeReport([], today: today, frame: frame, unit: VolumeUnit.sets),
      throwsUnimplementedError,
    );
  });
}
