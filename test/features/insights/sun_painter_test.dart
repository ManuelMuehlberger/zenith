import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/insights/sun_layout.dart';
import 'package:zenith/features/insights/sun_names.dart';
import 'package:zenith/features/insights/sun_painter.dart';
import 'package:zenith/theme/palettes.dart';

import '../../helpers/redesign_checks.dart';
import 'sun_fixtures.dart';

final _layout = SunLayout(lifetime(DateTime(2026, 10, 1)), 366);

SunPainter _painter({
  int? picked,
  SunLayout? layout,
  SunTones tones = SunTones.light,
}) => SunPainter(
  layout: layout ?? _layout,
  names: layerNames(layout ?? _layout, TextScaler.noScaling),
  tones: tones,
  picked: picked,
);

Future<void> _show(WidgetTester tester, SunPainter painter) => pumpZ(
  tester,
  Center(
    child: CustomPaint(
      key: const Key('sun'),
      painter: painter,
      size: const Size(366, 264),
    ),
  ),
);

void main() {
  testWidgets('draws the sun behind the mountain and its names', (
    tester,
  ) async {
    await _show(tester, _painter());

    expect(
      find.byKey(const Key('sun')),
      paints
        ..rect(color: SunTones.light.sky)
        ..circle(color: SunPalette.light)
        ..path(color: SunPalette.layers[3])
        ..path(color: SunPalette.layers[2])
        ..path(color: SunPalette.layers[1])
        ..path(color: SunPalette.layers[0])
        ..paragraph()
        ..paragraph()
        ..paragraph()
        ..paragraph(),
    );
  });

  testWidgets('lights the picked period and drops the names', (tester) async {
    await _show(tester, _painter(picked: 1));

    final sun = find.byKey(const Key('sun'));
    // The arcs of the first ring stay as they are, only faded.
    var arcs = paints;
    for (var i = 0; i < _layout.rings.first.arcs.length; i++) {
      arcs = arcs..arc();
    }
    expect(sun, arcs..arc(color: SunPalette.picked));
    expect(
      sun,
      paints
        ..path(color: SunPalette.layers[3])
        ..path(color: SunPalette.layers[2])
        ..path(color: SunPalette.layers[1])
        ..path(color: SunPalette.layers[0])
        ..path(color: SunPalette.light),
    );
    expect(sun, isNot(paints..paragraph()));
  });

  testWidgets('is only sky without a workout', (tester) async {
    await _show(tester, _painter(layout: SunLayout(lifetime(null), 366)));

    expect(
      find.byKey(const Key('sun')),
      paints..rect(color: SunTones.light.sky),
    );
    expect(find.byKey(const Key('sun')), isNot(paints..path()));
  });

  test('paints again for another choice only', () {
    final painter = _painter();
    final same = SunPainter(
      layout: _layout,
      names: painter.names,
      tones: SunTones.light,
    );

    expect(same.shouldRepaint(painter), isFalse);
    expect(_painter(picked: 0).shouldRepaint(painter), isTrue);
  });

  testWidgets('lights a ring of a single workout, whatever its tone', (
    tester,
  ) async {
    // The lightest tone is the white of an empty ring too.
    final day = [
      for (var i = 1; i < 30; i++) DateTime(2026, 11, i),
    ].firstWhere((day) => SunLayout.brightnessOf(day) == 1);
    final layout = SunLayout(lifetime(day, every: 400), 366);
    const index = 0;

    expect(layout.rings[index].arcs.single.brightness, 1);
    expect(layout.rings[index].empty, isFalse);
    expect(layout.rings.last.empty, isTrue);
    await _show(tester, _painter(layout: layout, picked: index));

    expect(find.byKey(const Key('sun')), paints..arc(color: SunPalette.picked));
  });

  testWidgets('has another sky and other pieces in dark', (tester) async {
    await _show(tester, _painter(tones: SunTones.dark));

    final first = _layout.rings.first.arcs.first.brightness;
    expect(
      find.byKey(const Key('sun')),
      paints
        ..rect(color: SunTones.dark.sky)
        ..circle(color: SunPalette.light)
        ..arc(color: Color.lerp(SunTones.dark.faint, SunPalette.light, first)),
    );
    expect(_painter(tones: SunTones.dark).shouldRepaint(_painter()), isTrue);
  });
}
