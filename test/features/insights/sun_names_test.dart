import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/insights/sun_layout.dart';
import 'package:zenith/features/insights/sun_names.dart';

import '../../helpers/redesign_checks.dart';
import 'sun_fixtures.dart';

SunLayout _layout({double width = 366, List<Muscle>? muscles}) => SunLayout(
  muscles == null
      ? lifetime(DateTime(2025, 1, 6))
      : lifetime(DateTime(2025, 1, 6), muscles: muscles),
  width,
);

void main() {
  setUpAll(loadZenithFonts);

  test('each name stays inside its layer', () {
    final layout = _layout();
    final names = layerNames(layout, TextScaler.noScaling);

    expect(names.map((n) => n.text), [
      'Legs',
      'Back',
      'Chest, shoulders',
      'Arms, core',
    ]);
    for (final name in names) {
      expect(name.at.dx, 366 - 12);
      expect(name.angle, lessThanOrEqualTo(0.04));
      expect(name.at.dy, greaterThan(layout.edgeAt(name.at.dx, name.layer)));
      if (name.layer > 0) {
        expect(name.at.dy, lessThan(layout.edgeAt(name.at.dx, name.layer - 1)));
      }
    }
  });

  test('the lowest name stays off the edge of the card', () {
    for (final since in [DateTime(2026, 10, 10), DateTime(2025, 1, 6)]) {
      final layout = SunLayout(lifetime(since), 366);
      final legs = layerNames(layout, TextScaler.noScaling).first;

      expect(legs.text, 'Legs');
      expect(legs.at.dy, lessThan(layout.height - 5));
    }
  });

  test('leaves out a layer that holds nothing', () {
    final names = layerNames(
      _layout(muscles: [Muscle.quads]),
      TextScaler.noScaling,
    );

    expect(names.map((n) => n.text), ['Legs']);
  });

  test('large text gives way when names would be lost', () {
    final names = layerNames(_layout(), const TextScaler.linear(4));

    expect(names, hasLength(4));
    expect(names.map((n) => n.scaler).toSet(), {TextScaler.noScaling});
  });
}
