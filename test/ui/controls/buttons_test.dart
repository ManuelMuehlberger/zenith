import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/icons.dart';
import 'package:zenith/ui/press.dart';

import '../../helpers/contrast.dart';
import '../../helpers/redesign_checks.dart';

const _z = ZColors.light;

/// The colour of the box that [finder] stands in.
Color? _fill(WidgetTester tester, Finder finder) {
  final box = tester.widget<Container>(
    find.ancestor(of: finder, matching: find.byType(Container)).first,
  );
  return switch (box.decoration) {
    BoxDecoration(:final color) => color,
    ShapeDecoration(:final color) => color,
    _ => null,
  };
}

void main() {
  testWidgets('buttons have their final heights and colours', (tester) async {
    await pumpZ(
      tester,
      Column(
        children: [
          const ZButton('Give it a name', onPressed: null),
          ZButton('Add exercises', kind: ZButtonKind.dashed, onPressed: () {}),
          ZSmallButton('Finish', onPressed: () {}),
        ],
      ),
    );

    expect(tester.getSize(find.byType(ZButton).first), const Size(390, 56));
    expect(tester.getSize(find.byType(ZButton).last), const Size(390, 60));
    expect(tester.getSize(find.byType(ZSmallButton)).height, 44);
    expect(_fill(tester, find.text('Give it a name')), _z.line);
    expect(
      tester.widget<Text>(find.text('Give it a name')).style!.color,
      _z.inkSoft,
    );
  });

  testWidgets('a main button on dark is white, on a dark card black', (
    tester,
  ) async {
    await pumpZ(
      tester,
      Column(
        children: [
          ZButton('Start', onDark: true, onPressed: () {}),
          ZButton('Go', onDark: true, onColor: true, onPressed: () {}),
        ],
      ),
    );

    expect(_fill(tester, find.text('Start')), _z.onNight);
    expect(tester.widget<Text>(find.text('Start')).style!.color, _z.ink);
    expect(_fill(tester, find.text('Go')), _z.ink);
  });

  testWidgets('a second button on dark is grey with white text', (
    tester,
  ) async {
    await pumpZ(
      tester,
      ZButton(
        'Pause',
        kind: ZButtonKind.second,
        onDark: true,
        onPressed: () {},
      ),
    );

    expect(_fill(tester, find.text('Pause')), _z.noteButton);
    expect(tester.widget<Text>(find.text('Pause')).style!.color, _z.onNight);
  });

  testWidgets('on orange both buttons look the same in both appearances', (
    tester,
  ) async {
    for (final dark in [false, true]) {
      await pumpZ(
        tester,
        Column(
          children: [
            for (final kind in [ZButtonKind.main, ZButtonKind.second])
              ZButton(
                kind.name,
                kind: kind,
                onColor: true,
                onOrange: true,
                onPressed: () {},
              ),
          ],
        ),
        dark: dark,
      );
      await tester.pumpAndSettle();

      final black = _fill(tester, find.text('main'))!;
      final white = _fill(tester, find.text('second'))!;
      final text = tester.widget<Text>(find.text('main')).style!.color!;
      expect(black, _z.onPaper);
      expect(contrastOf(text, black), greaterThan(10));
      expect(contrastOf(white, black), greaterThan(10));
      expect(tester.widget<Text>(find.text('second')).style!.color, black);
    }
  });

  testWidgets('in dark the main button is white, others quiet', (tester) async {
    const dark = ZColors.dark;
    await pumpZ(
      tester,
      Column(
        children: [
          ZButton('main', onPressed: () {}),
          for (final onColor in [false, true])
            ZButton(
              'second $onColor',
              kind: ZButtonKind.second,
              onColor: onColor,
              onPressed: () {},
            ),
        ],
      ),
      dark: true,
    );

    final main = _fill(tester, find.text('main'))!;
    expect(contrastOf(main, dark.card), greaterThan(10));
    for (final (name, ground) in [
      ('second false', dark.card),
      ('second true', dark.peach),
    ]) {
      final fill = _fill(tester, find.text(name))!;
      final text = tester.widget<Text>(find.text(name)).style!.color!;
      // Seen, but far less than the main button.
      expect(fill, isNot(ground));
      expect(contrastOf(fill, ground), lessThan(1.5));
      expect(contrastOf(text, fill), greaterThan(4.5));
    }
  });

  testWidgets('the outline of focus is black on orange', (tester) async {
    await pumpZ(
      tester,
      ZButton('Start', onOrange: true, onPressed: () {}),
      dark: true,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();

    final ring = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.foregroundPainter)
        .whereType<ZFocusRing>()
        .single;
    expect(contrastOf(ring.color, ZColors.dark.accent), greaterThan(4.5));
  });

  testWidgets('a raised button on a quiet area is lighter than it in dark', (
    tester,
  ) async {
    await pumpZ(
      tester,
      ZSmallButton(
        'Change',
        kind: ZSmallKind.raised,
        onFill: true,
        onPressed: () {},
      ),
      dark: true,
    );
    final color = tester
        .widgetList<Container>(find.byType(Container))
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .single
        .color!;
    expect(
      color.computeLuminance(),
      greaterThan(ZColors.dark.fill.computeLuminance()),
    );
  });

  testWidgets('a raised small button on dark is white with dark text', (
    tester,
  ) async {
    for (final dark in [false, true]) {
      await pumpZ(
        tester,
        ZSmallButton(
          'Change',
          kind: ZSmallKind.raised,
          onDark: true,
          onPressed: () {},
        ),
        dark: dark,
      );
      await tester.pumpAndSettle();

      final fill = _fill(tester, find.text('Change'))!;
      final text = tester.widget<Text>(find.text('Change')).style!.color!;
      expect(fill.computeLuminance(), greaterThan(0.85));
      expect(contrastOf(text, fill), greaterThan(10));
    }
  });

  testWidgets('the button for more has its dots side by side', (tester) async {
    var asked = 0;
    for (final (filled, onDark) in [
      (false, false),
      (true, false),
      (false, true),
    ]) {
      await pumpZ(
        tester,
        Center(
          child: ZMoreButton(
            label: 'More options',
            filled: filled,
            onDark: onDark,
            onPressed: () => asked++,
          ),
        ),
      );
      final sign = tester.widget<ZGlyph>(find.byType(ZGlyph));

      expect(sign.icon, ZIcon.more);
      expect(sign.color, onDark ? _z.onNight : _z.ink);
      expect(tester.getSize(find.byType(ZMoreButton)), const Size(48, 48));
      final circle = tester.widget<Container>(find.byType(Container).last);
      expect(
        (circle.decoration! as BoxDecoration).color,
        filled ? _z.card : null,
      );
      await tester.tap(find.bySemanticsLabel('More options'));
    }
    expect(asked, 3);
  });

  testWidgets('the info button is small and soft, with a large target', (
    tester,
  ) async {
    var asked = 0;
    for (final onDark in [false, true]) {
      await pumpZ(
        tester,
        Center(
          child: ZInfoButton(
            label: 'What this means',
            onDark: onDark,
            onPressed: () => asked++,
          ),
        ),
      );
      final sign = tester.widget<ZGlyph>(find.byType(ZGlyph));

      expect(sign.icon, ZIcon.info);
      expect(sign.size, 20);
      expect(sign.color, onDark ? _z.onNightSoft : _z.inkSoft);
      expect(tester.getSize(find.byType(ZInfoButton)), const Size(48, 48));
      await tester.tap(find.bySemanticsLabel('What this means'));
    }
    expect(asked, 2);
  });
}
