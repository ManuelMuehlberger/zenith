// What a component looks like in dark: a switch for it, and the grounds its
// texts and icons lie on.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_theme.dart';
import 'package:zenith/ui/icons.dart';

import 'contrast.dart';

/// Turns the phone dark or light, which the app follows. For pages on stores.
void setPhoneDark(WidgetTester tester, {bool dark = true}) {
  tester.platformDispatcher.platformBrightnessTestValue = dark
      ? Brightness.dark
      : Brightness.light;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
}

/// [child] in one appearance, dark by default, wherever it is pumped.
Widget inDark(Widget child, {bool dark = true}) => Theme(
  data: zenithTheme(dark ? Brightness.dark : Brightness.light),
  child: child,
);

/// What [widget] paints behind its child, one colour or those of a gradient.
List<Color> _paintBy(Widget widget) => switch (widget) {
  ColoredBox(:final color) => [color],
  DecoratedBox(
    decoration: BoxDecoration(:final color, :final gradient),
    position: DecorationPosition.background,
  ) =>
    gradient?.colors ?? [?color],
  DecoratedBox(decoration: ShapeDecoration(:final color?)) => [color],
  Material(:final color?) => [color],
  _ => const [],
};

/// The colours right behind [finder], see-through ones laid on what is below
/// them.
List<Color> groundsOf(WidgetTester tester, Finder finder) {
  final layers = <List<Color>>[];
  tester.element(finder).visitAncestorElements((element) {
    final colors = _paintBy(element.widget);
    if (colors.isEmpty) return true;
    layers.add(colors);
    return colors.any((color) => color.a < 1);
  });
  expect(layers, isNotEmpty, reason: 'nothing behind $finder');
  return layers.reversed.reduce(
    (below, above) => [
      for (final color in above)
        for (final ground in below) Color.alphaBlend(color, ground),
    ],
  );
}

double _leastContrast(WidgetTester tester, Finder finder, Color color) =>
    groundsOf(
      tester,
      finder,
    ).map((ground) => contrastOf(color, ground)).reduce(math.min);

/// Every text inside [finder] has 4.5 to 1 with what is behind it (CO1).
void expectTextsRead(WidgetTester tester, Finder finder) {
  final texts = find.descendant(of: finder, matching: find.byType(RichText));
  expect(texts, findsWidgets);
  for (var i = 0; i < texts.evaluate().length; i++) {
    final text = tester.widget<RichText>(texts.at(i)).text;
    expect(
      _leastContrast(tester, texts.at(i), text.style!.color!),
      greaterThanOrEqualTo(4.5),
      reason: text.toPlainText(),
    );
  }
}

/// Every icon with a colour of its own inside [finder] has 3 to 1.
void expectIconsRead(WidgetTester tester, Finder finder) {
  final icons = find.descendant(
    of: finder,
    matching: find.byWidgetPredicate((w) => w is ZGlyph && w.color != null),
  );
  expect(icons, findsWidgets);
  for (var i = 0; i < icons.evaluate().length; i++) {
    final icon = tester.widget<ZGlyph>(icons.at(i));
    expect(
      _leastContrast(tester, icons.at(i), icon.color!),
      greaterThanOrEqualTo(3),
      reason: '${icon.icon}',
    );
  }
}

/// Whether something is painted with exactly this colour, for painters.
PaintPattern paintsColour(Color colour) => paints
  ..something(
    (_, arguments) => arguments.whereType<Paint>().any(
      (paint) => paint.color.toARGB32() == colour.toARGB32(),
    ),
  );
