import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/insights/sun_card.dart';
import 'package:zenith/features/insights/sun_painter.dart';

import '../../helpers/contrast.dart';
import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'sun_fixtures.dart';

/// Six workouts of 4,800 kg: three in October 2026, two in November and one
/// in December.
final _months = lifetime(DateTime(2026, 10, 1), every: 14);

Future<void> _show(
  WidgetTester tester,
  LifetimeReport report, {
  WeightUnit unit = WeightUnit.kg,
  double textScale = 1,
}) => pumpZ(
  tester,
  SingleChildScrollView(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: SunCard(report: report, unit: unit),
    ),
  ),
  textScale: textScale,
);

Finder get _picture =>
    find.byWidgetPredicate((w) => w is CustomPaint && w.painter is SunPainter);

int? _picked(WidgetTester tester) =>
    (tester.widget<CustomPaint>(_picture).painter! as SunPainter).picked;

/// A place in the picture as parts of its size.
Offset _at(WidgetTester tester, double x, double y) {
  final box = tester.getRect(_picture);
  return Offset(box.left + box.width * x, box.top + box.height * y);
}

void main() {
  testWidgets('says everything lifted since the first workout', (tester) async {
    await _show(tester, _months);

    expect(find.text('28,800 kg'), findsOneWidget);
    expect(find.text('6 workouts'), findsOneWidget);
    expect(find.text('since October 2026'), findsOneWidget);
  });

  testWidgets('says it in lb', (tester) async {
    await _show(tester, _months, unit: WeightUnit.lb);

    expect(find.text('63,493 lb'), findsOneWidget);
  });

  testWidgets('a tap picks a period, a second one lets it go', (tester) async {
    await _show(tester, _months);

    // The mountain, at its right end.
    await tester.tapAt(_at(tester, 0.98, 0.97));
    await tester.pump();
    expect(_picked(tester), 2);
    expect(find.text('+4,800 kg'), findsOneWidget);
    expect(find.text('1 workout'), findsOneWidget);
    expect(find.text('in December 2026'), findsOneWidget);

    await tester.tapAt(_at(tester, 0.98, 0.97));
    await tester.pump();
    expect(_picked(tester), isNull);
  });

  testWidgets('the sun picks a ring and the empty sky clears it', (
    tester,
  ) async {
    await _show(tester, _months);

    await tester.tapAt(_at(tester, 0.02, 0.9));
    await tester.pump();
    expect(_picked(tester), 0);
    expect(find.text('3 workouts'), findsOneWidget);
    expect(find.text('in October 2026'), findsOneWidget);

    await tester.tapAt(_at(tester, 0.05, 0.1));
    await tester.pump();
    expect(_picked(tester), isNull);
  });

  testWidgets('drags along the mountain and leaves scrolling alone', (
    tester,
  ) async {
    await _show(tester, _months);

    final drag = await tester.startGesture(_at(tester, 0.02, 0.98));
    await drag.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(_picked(tester), 0);
    await drag.moveTo(_at(tester, 0.98, 0.98));
    await tester.pump();
    expect(_picked(tester), 2);
    await drag.up();

    final before = tester.getTopLeft(_picture).dy;
    await pumpZ(
      tester,
      ListView(
        children: [
          SunCard(report: _months, unit: WeightUnit.kg),
          const SizedBox(height: 2000),
        ],
      ),
    );
    await tester.drag(_picture, const Offset(0, -100));
    await tester.pump();
    expect(tester.getTopLeft(_picture).dy, lessThan(before));
  });

  testWidgets('offers the periods to screen readers and keys', (tester) async {
    final semantics = tester.ensureSemantics();
    await _show(tester, _months);

    const all = '28,800 kg lifted in 6 workouts since October 2026';
    final node = find.bySemanticsLabel(all);
    expect(
      tester.getSemantics(node),
      isSemantics(
        label: all,
        value: 'December 2026',
        decreasedValue: '+9,600 kg 2 workouts in November 2026',
        hasDecreaseAction: true,
        hasIncreaseAction: false,
      ),
    );

    tester.semantics.decrease(find.semantics.byLabel(all));
    await tester.pump();
    expect(_picked(tester), 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(_picked(tester), 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(_picked(tester), isNull);
    semantics.dispose();
  });

  testWidgets('counts workouts without any weight', (tester) async {
    await _show(tester, lifetime(DateTime(2026, 10, 1), every: 14, kg: 0));

    expect(find.text('6 workouts'), findsOneWidget);
    expect(find.text('since October 2026'), findsOneWidget);

    await tester.tapAt(_at(tester, 0.98, 0.97));
    await tester.pump();
    expect(find.text('1 workout'), findsOneWidget);
    expect(find.text('in December 2026'), findsOneWidget);
  });

  testWidgets('names a quarter after a comma', (tester) async {
    await _show(tester, lifetime(DateTime(2023, 1, 2), every: 7));

    await tester.tapAt(_at(tester, 0.98, 0.97));
    await tester.pump();

    expect(find.text('Oct to Dec 2026'), findsOneWidget);
  });

  testWidgets('forgets the choice with a new history', (tester) async {
    await _show(tester, _months);
    await tester.tapAt(_at(tester, 0.98, 0.97));
    await tester.pump();

    await _show(tester, lifetime(DateTime(2026, 11, 1), every: 14));

    expect(_picked(tester), isNull);
  });

  testWidgets('fits large text on a narrow phone', (tester) async {
    final years = lifetime(DateTime(2025, 1, 6));
    await _show(tester, years);
    final plain = tester.getSize(find.byType(SunCard)).height;
    expect(plain, 264);
    await _show(tester, years, textScale: 2);

    expect(tester.takeException(), isNull);
    // The sky grows with the words, so that the mountain stays below them.
    final card = tester.getRect(find.byType(SunCard));
    expect(card.height, greaterThan(plain + 30));
    final painter = tester.widget<CustomPaint>(_picture).painter! as SunPainter;
    expect(
      tester.getBottomLeft(find.text('since January 2025')).dy - card.top,
      lessThan(painter.layout.edgeAt(card.width, 3) - 5),
    );
  });

  testWidgets('its words read on the dark sky', (tester) async {
    await pumpZ(tester, inDark(SunCard(report: _months, unit: WeightUnit.kg)));

    final sky =
        (tester.widget<CustomPaint>(_picture).painter! as SunPainter).tones.sky;
    for (final text in ['28,800 kg', '6 workouts', 'since October 2026']) {
      final color = tester.widget<Text>(find.text(text)).style!.color!;
      expect(contrastOf(color, sky), greaterThan(4.5), reason: text);
    }
  });
}
