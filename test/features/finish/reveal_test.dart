import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/finish/reveal.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../../helpers/redesign_checks.dart';

const _box = SizedBox.square(key: Key('box'), dimension: 20);

/// The one of the widget under test, which is the closest to the box.
double _opacity(WidgetTester tester) => tester
    .widget<Opacity>(
      find
          .ancestor(of: find.byKey(_box.key!), matching: find.byType(Opacity))
          .first,
    )
    .opacity;

void main() {
  test('counts from its delay', () {
    final half = revealTime.inMicroseconds / 2;
    final delay = Duration(microseconds: half.round());

    expect(revealed(0.5, delay, ZMotion.drop), 0);
    expect(revealed(1, delay, delay), 1);
    expect(revealed(0.75, delay, delay), closeTo(0.5, 0.01));
  });

  testWidgets('a card rises into its place', (tester) async {
    await pumpZ(
      tester,
      const Rise(reveal: AlwaysStoppedAnimation(0), child: _box),
    );
    final below = tester.getTopLeft(find.byKey(_box.key!)).dy;
    expect(_opacity(tester), 0);

    await pumpZ(
      tester,
      const Rise(reveal: AlwaysStoppedAnimation(1), child: _box),
    );

    expect(_opacity(tester), 1);
    expect(below - tester.getTopLeft(find.byKey(_box.key!)).dy, 36);
  });

  testWidgets('a medal is stamped on after a moment', (tester) async {
    await pumpZ(
      tester,
      const Stamp(reveal: AlwaysStoppedAnimation(0.3), child: _box),
    );
    expect(_opacity(tester), 0);

    await pumpZ(
      tester,
      const Stamp(reveal: AlwaysStoppedAnimation(1), child: _box),
    );

    expect(_opacity(tester), 1);
    expect(tester.getRect(find.byKey(_box.key!)).width, 20);
  });

  testWidgets('the button slides up', (tester) async {
    await pumpZ(
      tester,
      const SlideUp(reveal: AlwaysStoppedAnimation(0), child: _box),
    );
    final below = tester.getTopLeft(find.byKey(_box.key!)).dy;

    await pumpZ(
      tester,
      const SlideUp(reveal: AlwaysStoppedAnimation(1), child: _box),
    );

    expect(below - tester.getTopLeft(find.byKey(_box.key!)).dy, 110);
  });
}
