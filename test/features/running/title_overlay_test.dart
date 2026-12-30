import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/cover.dart';

import '../../helpers/dark.dart';
import 'running_harness.dart';

Future<void> _fresh(SampleStores stores) => stores.session.start(
  stores.plans.plans.firstWhere((plan) => plan.id == 'push-day'),
);

Future<Running> _start(
  WidgetTester tester, {
  Size size = const Size(390, 844),
}) => Running.pump(
  tester,
  variant: SampleVariant.full,
  prepare: _fresh,
  size: size,
);

double _cover(WidgetTester tester) =>
    tester.getRect(find.byType(WorkoutCover)).width;

void main() {
  testWidgets('a new workout starts with its large cover', (tester) async {
    await _start(tester);

    expect(_cover(tester), 148);
    expect(find.textContaining('4 exercises, about'), findsOneWidget);
  });

  testWidgets('the cover shrinks into the header and comes out again', (
    tester,
  ) async {
    final page = await _start(tester);

    await page.roll(-150);
    expect(_cover(tester), 40);
    expect(find.textContaining('exercises, about'), findsNothing);

    await page.roll(150);
    expect(_cover(tester), 148);
  });

  testWidgets('after the first set it stays in the header', (tester) async {
    final page = await _start(tester);

    await page.tap('Log set 1');
    page.stores.session.skipRest();
    await tester.pumpAndSettle();
    await page.roll(150);

    expect(_cover(tester), 40);
  });

  testWidgets('a low window has a smaller cover, a very low one none', (
    tester,
  ) async {
    await _start(tester, size: const Size(320, 568));
    expect(tester.takeException(), isNull);
    expect(_cover(tester), lessThan(148));
    expect(tester.getBottomLeft(find.text('Log set 1')).dy, lessThan(568));

    await _start(tester, size: const Size(320, 480));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('exercises, about'), findsNothing);
  });

  testWidgets('with large text the cover leaves the open set its room', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    await Running.pump(
      tester,
      variant: SampleVariant.full,
      prepare: _fresh,
      size: const Size(390, 844),
      textScale: 1.95,
    );

    expect(_cover(tester), inExclusiveRange(64, 148));
  });

  testWidgets('the large cover has the shadow of its appearance', (
    tester,
  ) async {
    for (final dark in [false, true]) {
      setPhoneDark(tester, dark: dark);
      await _start(tester);
      final tones = dark ? ShadowTones.dark : ShadowTones.light;

      expect(
        find.ancestor(
          of: find.byType(WorkoutCover),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Container &&
                widget.decoration is BoxDecoration &&
                listEquals(
                  (widget.decoration! as BoxDecoration).boxShadow,
                  tones.startCover,
                ),
          ),
        ),
        findsOneWidget,
      );
    }
  });
}
