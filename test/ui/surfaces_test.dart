import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/press.dart';
import 'package:zenith/ui/surfaces.dart';

import '../helpers/contrast.dart';
import '../helpers/redesign_checks.dart';

const _z = ZColors.light;

Widget _page({VoidCallback? tap}) => ZPage(
  header: const ZHeader(title: 'Title'),
  bottom: const Text('bottom'),
  children: [
    ZCard(onTap: tap, semanticLabel: 'Card', child: const Text('card')),
    ZRow(title: 'row', value: '1', arrow: true, onTap: tap),
    const ZSectionTitle('section', note: 'note'),
    const ZChangePill('Same'),
    ZProblemCard(text: 'problem', onRetry: tap ?? () {}),
  ],
);

double _scaleAbove(WidgetTester tester, String text) => tester
    .widget<AnimatedScale>(
      find.ancestor(of: find.text(text), matching: find.byType(AnimatedScale)),
    )
    .scale;

Color? _colorOf(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(find.text(text)).text.style!.color;

class _Wide extends StatelessWidget implements ZEdgeToEdge {
  const _Wide();

  @override
  Widget build(BuildContext context) => const SizedBox(height: 40);
}

void main() {
  testWidgets('a page shows header, children and bottom', (tester) async {
    var taps = 0;
    await pumpZ(tester, _page(tap: () => taps++));

    for (final text in ['Title', 'section', 'Same', 'problem', 'bottom']) {
      expect(find.text(text), findsOneWidget);
    }
    await tester.tap(find.text('card'));
    await tester.tap(find.text('row'));
    await tester.tap(find.text('Try again'));
    expect(taps, 3);
    expect(tester.getTopLeft(find.byType(ZCard).first), const Offset(12, 68));
    expect(tester.getTopLeft(find.text('Title')).dx, 56);
    expect(tester.getTopLeft(find.text('bottom')).dx, 14);
  });

  testWidgets('content is 480 wide at most', (tester) async {
    await pumpZ(tester, _page(), size: const Size(700, 800));

    final card = tester.getRect(find.byType(ZCard).first);
    expect(card.width, 480);
    expect(card.center.dx, 350);
  });

  testWidgets('a child can reach the screen edges', (tester) async {
    for (final (width, left, right) in const [
      (390.0, 0.0, 390.0),
      (800.0, 148.0, 652.0),
    ]) {
      await pumpZ(
        tester,
        const ZPage(
          header: SizedBox(),
          children: [
            _Wide(),
            SizedBox(key: Key('other'), height: 20),
          ],
        ),
        size: Size(width, 844),
      );
      final wide = tester.getRect(find.byType(_Wide));
      final other = tester.getRect(find.byKey(const Key('other')));
      expect((wide.left, wide.right), (left, right));
      expect((other.left, other.right), (left + 12, right - 12));
    }
  });

  testWidgets('one card builds only the rows in sight', (tester) async {
    await pumpZ(
      tester,
      ZPage.oneCard(
        header: const ZHeader(title: 'Title'),
        children: [
          for (var i = 0; i < 100; i++)
            SizedBox(height: 100, child: Text('row $i')),
        ],
      ),
    );

    expect(
      tester.getTopLeft(find.text('row 0')).dx,
      ZSize.margin + ZSize.cardPadding,
    );
    expect(find.text('row 99'), findsNothing);
    await tester.scrollUntilVisible(find.text('row 99'), 900);
    expect(find.text('row 0'), findsNothing);
  });

  testWidgets('a tab page ends 16 below its last card, others 20', (
    tester,
  ) async {
    for (final (inTab, end) in [(true, 16.0), (false, 20.0)]) {
      await pumpZ(
        tester,
        ZPage(
          inTab: inTab,
          header: const SizedBox(),
          children: const [SizedBox(height: 40)],
        ),
      );
      final list = tester.widget<ListView>(find.byType(ListView));
      expect(list.padding!.resolve(TextDirection.ltr).bottom, end);
    }
  });

  testWidgets('a tab page has its title at 20', (tester) async {
    await pumpZ(
      tester,
      const ZPage(
        header: ZHeader(title: 'Insights', back: false),
        children: [],
      ),
    );

    expect(tester.getTopLeft(find.text('Insights')).dx, 20);
    expect(tester.getSize(find.byType(ZHeader)).height, 68);
    expect(find.bySemanticsLabel('Back'), findsNothing);
  });

  testWidgets('its first child can take the room that is left', (tester) async {
    Future<void> show(double first) => pumpZ(
      tester,
      ZPage(
        header: const ZHeader(title: 'Filled'),
        fills: true,
        children: [
          SizedBox(key: const Key('first'), height: first),
          const SizedBox(key: Key('last'), height: 100),
        ],
      ),
    );

    await show(50);
    expect(tester.getRect(find.byKey(const Key('last'))).bottom, 844 - 20);
    expect(tester.getTopLeft(find.byKey(const Key('first'))).dy, 68);

    await show(2000);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const Key('last'))).bottom, 844 - 20);
  });

  testWidgets('targets are large enough and named', (tester) async {
    await pumpZ(tester, _page(tap: () {}));

    await expectAccessibleTargets(tester);
  });

  testWidgets('large text fits, and a value moves below', (tester) async {
    await expectFitsLargeText(tester, _page(tap: () {}));

    expect(
      tester.getTopLeft(find.text('1')).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(find.text('row')).dy),
    );
  });

  testWidgets('a card shrinks while pressed', (tester) async {
    await pumpZ(tester, _page(tap: () {}));

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('card')),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(_scaleAbove(tester, 'card'), 0.95);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(_scaleAbove(tester, 'card'), 1);
  });

  testWidgets('keyboard focus reaches a card and activates it', (tester) async {
    var taps = 0;
    await pumpZ(tester, _page(tap: () => taps++));

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(taps, 1);
  });

  testWidgets('second text follows the surface', (tester) async {
    await pumpZ(
      tester,
      Column(
        children: [
          for (final surface in ZSurface.values)
            ZCard(
              surface: surface,
              child: ZRow(title: '${surface.name} row', subtitle: surface.name),
            ),
        ],
      ),
    );

    expect(_colorOf(tester, 'white'), _z.inkSoft);
    expect(_colorOf(tester, 'orange'), _z.onAccent);
    expect(_colorOf(tester, 'peach'), _z.onPeachSoft);
    expect(_colorOf(tester, 'steel'), _z.onSteelSoft);
    expect(_colorOf(tester, 'night'), _z.onNightSoft);
    expect(_colorOf(tester, 'night row'), _z.onNight);
  });

  testWidgets('rows are 68, 52 and 56 high', (tester) async {
    await pumpZ(
      tester,
      const Column(
        children: [
          ZRow(title: 'plain', key: Key('plain')),
          ZRow(
            title: 'picture',
            subtitle: 'second',
            leading: SizedBox.square(dimension: 48),
            divider: false,
            key: Key('picture'),
          ),
          ZRow(title: 'setting', kind: ZRowKind.setting, key: Key('setting')),
        ],
      ),
    );

    double height(String key) => tester.getSize(find.byKey(Key(key))).height;
    expect(height('plain'), 52);
    expect(height('picture'), 68);
    expect(height('setting'), 56);
  });

  test('every cover colour has its surface', () {
    expect(CoverColor.values.map(surfaceOf).map((s) => s.name), [
      'orange',
      'peach',
      'steel',
      'night',
      'white',
    ]);
  });

  test('the top light stays on the upper edge', () {
    const light = ZTopLight(Color(0x47FFFFFF));
    expect(
      (Canvas canvas) => light.paint(canvas, const Size(200, 100)),
      paints..path(
        includes: const [Offset(100, 0.5)],
        // Below it, at the lower corners and between the lower corners.
        excludes: const [Offset(100, 2), Offset(1, 40), Offset(100, 56.5)],
      ),
    );
    expect(light.shouldRepaint(const ZTopLight(Color(0x47FFFFFF))), isFalse);
    expect(light.shouldRepaint(const ZTopLight(Color(0xB3FFFFFF))), isTrue);
  });

  testWidgets('the focus outline stands out from light and dark cards', (
    tester,
  ) async {
    for (final (surface, color) in [
      (ZSurface.white, ZColors.light.ink),
      (ZSurface.night, ZColors.light.accent),
    ]) {
      await pumpZ(
        tester,
        ZCard(
          key: ValueKey(surface),
          surface: surface,
          onTap: () {},
          child: const Text('Card'),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final ring = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((paint) => paint.foregroundPainter)
          .whereType<ZFocusRing>()
          .single;
      expect(ring.color, color);
    }
  });

  testWidgets('a problem can have further ways out', (tester) async {
    var other = 0;
    var last = 0;
    await pumpZ(
      tester,
      ZProblemCard(
        text: 'problem',
        onRetry: () {},
        others: [
          (label: 'Save it', onPressed: () => other++),
          (label: 'Replace it', onPressed: () => last++),
        ],
      ),
    );

    await tester.tap(find.text('Save it'));
    await tester.tap(find.text('Replace it'));

    expect((other, last), (1, 1));
    expect(
      tester.getTopLeft(find.text('Save it')).dy,
      greaterThan(tester.getTopLeft(find.text('Try again')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Replace it')).dy,
      greaterThan(tester.getTopLeft(find.text('Save it')).dy),
    );
  });

  testWidgets('a compact pill is low and wide, outlined when less', (
    tester,
  ) async {
    await pumpZ(
      tester,
      const ZChangePill('−2 kg', outlined: true, compact: true),
    );

    final size = tester.getSize(find.byType(ZChangePill));
    expect(size.height, 28);
    expect(size.width, greaterThanOrEqualTo(68));
    final box = tester.widget<Container>(
      find.descendant(
        of: find.byType(ZChangePill),
        matching: find.byType(Container),
      ),
    );
    final shape = (box.decoration! as ShapeDecoration).shape as StadiumBorder;
    expect(shape.side.color, _z.dashed);
  });

  testWidgets('a small header sets its title one size down', (tester) async {
    await pumpZ(
      tester,
      const ZPage(
        header: ZHeader(title: 'Push day', small: true),
        children: [],
      ),
    );

    final title = tester.widget<Text>(find.text('Push day'));
    expect(title.style!.fontSize, ZText.heading.fontSize);
  });

  testWidgets('first text and dividers fit every card in both appearances', (
    tester,
  ) async {
    for (final (dark, z) in [(false, _z), (true, ZColors.dark)]) {
      await pumpZ(
        tester,
        Column(
          children: [
            for (final surface in ZSurface.values)
              ZCard(
                surface: surface,
                child: ZRow(title: surface.name),
              ),
          ],
        ),
        dark: dark,
      );
      await tester.pumpAndSettle();

      for (final (surface, ground) in [
        (ZSurface.orange, z.accent),
        (ZSurface.peach, z.peach),
        (ZSurface.steel, z.steel.colors.first),
        (ZSurface.night, z.night.colors.first),
      ]) {
        final text = _colorOf(tester, surface.name)!;
        final row = find.ancestor(
          of: find.text(surface.name),
          matching: find.byType(DecoratedBox),
        );
        final line =
            (tester.widget<DecoratedBox>(row.first).decoration as BoxDecoration)
                .border!
                .bottom
                .color;
        expect(contrastOf(text, ground), greaterThan(4.5), reason: '$surface');
        expect(contrastOf(line, ground), greaterThan(1.3), reason: '$surface');
        // Both are lighter than the ground, or both are darker.
        final light = ground.computeLuminance();
        expect(
          Color.alphaBlend(line, ground).computeLuminance() > light,
          text.computeLuminance() > light,
          reason: '$surface',
        );
      }
    }
  });

  testWidgets('in dark each card of a workout has the ground of its plan', (
    tester,
  ) async {
    for (final dark in [false, true]) {
      await pumpZ(
        tester,
        Column(
          children: [
            for (final color in CoverColor.values)
              ZCard(workout: color, child: Text(color.name)),
          ],
        ),
        dark: dark,
      );
      await tester.pumpAndSettle();
      final looks = tester.element(find.byType(Column).first).art.covers.looks;
      for (final color in CoverColor.values) {
        final card = tester.widget<Container>(
          find
              .ancestor(
                of: find.text(color.name),
                matching: find.byType(Container),
              )
              .last,
        );
        final ground = card.decoration! as BoxDecoration;
        if (dark) {
          final look = looks[color.index];
          expect(ground.gradient, look.gradient, reason: color.name);
          expect(ground.color, look.background, reason: color.name);
        }
        expect(
          tester.widget<ZCard>(find.byType(ZCard).at(color.index)).surface,
          surfaceOf(color),
        );
      }
    }
  });

  testWidgets('a card can have actions for a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(
      tester,
      ZCard(
        semanticLabel: 'Push day',
        onTap: () {},
        actions: {const CustomSemanticsAction(label: 'Delete workout'): () {}},
        child: const SizedBox(height: 40),
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Push day')),
      containsSemantics(
        customActions: const [CustomSemanticsAction(label: 'Delete workout')],
      ),
    );
    semantics.dispose();
  });
}
