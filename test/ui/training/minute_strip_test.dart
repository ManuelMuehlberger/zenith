import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/training/minute_strip.dart';

import '../../helpers/letters.dart';
import '../../helpers/redesign_checks.dart';
import 'parent.dart';

class _Parent extends StatefulWidget {
  const _Parent(this.minutes);
  final int minutes;

  @override
  State<_Parent> createState() => _ParentState();
}

class _ParentState extends State<_Parent> {
  late int minutes = widget.minutes;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: ZMinuteStrip(
      minutes: minutes,
      onChanged: (next) => setState(() => minutes = next),
    ),
  );
}

int _minutes(WidgetTester tester) =>
    tester.state<_ParentState>(find.byType(_Parent)).minutes;

final _strip = find.byType(ClipRRect);

Future<void> _tap(WidgetTester tester, int places) async {
  await tester.tapAt(tester.getCenter(_strip) + Offset(places * 74, 0));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a swipe rolls a minute at a time, each one felt', (
    tester,
  ) async {
    await pumpZ(tester, const _Parent(20));
    final ticks = countTicks(tester);
    expect(find.text('20 min'), findsOneWidget);

    await slowDrag(tester, _strip, const Offset(-222, 0));

    expect(_minutes(tester), 23);
    expect(ticks, hasLength(3));
    await slowDrag(tester, _strip, const Offset(148, 0));
    expect(_minutes(tester), 21);
  });

  testWidgets('a flick goes on', (tester) async {
    await pumpZ(tester, const _Parent(20));

    await tester.fling(_strip, const Offset(-100, 0), 2000);
    await tester.pumpAndSettle();

    expect(_minutes(tester), greaterThan(23));
  });

  testWidgets('a tap on a neighbour goes there', (tester) async {
    await pumpZ(tester, const _Parent(20));

    await _tap(tester, 2);
    expect(_minutes(tester), 22);
    await _tap(tester, -1);
    expect(_minutes(tester), 21);
  });

  testWidgets('goes from 1 to 180 minutes', (tester) async {
    await pumpZ(tester, const _Parent(2));
    await slowDrag(tester, _strip, const Offset(400, 0));
    expect(_minutes(tester), 1);

    await pumpZ(tester, const SizedBox.shrink());
    await pumpZ(tester, const _Parent(179));
    await slowDrag(tester, _strip, const Offset(-400, 0));
    expect(_minutes(tester), 180);
  });

  testWidgets('a longer time from before stays', (tester) async {
    await pumpZ(tester, const _Parent(240));

    expect(find.text('4 h'), findsOneWidget);
    expect(_minutes(tester), 240);
  });

  testWidgets('is a slider for a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const _Parent(1));
    final strip = find.semantics.byLabel('Time');
    String value() => tester
        .getSemantics(find.bySemanticsLabel('Time'))
        .getSemanticsData()
        .value;

    expect(value(), '1 minute');
    tester.semantics.increase(strip);
    await tester.pumpAndSettle();
    expect((_minutes(tester), value()), (2, '2 minutes'));
    tester.semantics.decrease(strip);
    await tester.pumpAndSettle();
    expect(_minutes(tester), 1);
    semantics.dispose();
  });

  testWidgets('goes at once with reduced motion', (tester) async {
    await pumpZ(tester, const _Parent(20), calm: true);

    await tester.tapAt(tester.getCenter(_strip) + const Offset(148, 0));
    await tester.pump();

    expect(_minutes(tester), 22);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('draws no letters while it rolls', (tester) async {
    await pumpZ(tester, const _Parent(9));
    final before = lettersOf(tester);

    final finger = await tester.startGesture(tester.getCenter(_strip));
    await finger.moveBy(const Offset(-30, 0));
    await finger.moveBy(const Offset(-10, 0));
    await tester.pump();

    // Only the letters of the title, which have one size.
    expect(
      {for (final letters in lettersOf(tester)) letters.size},
      {for (final letters in before) letters.size},
    );
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('fits 200% text on a small phone', (tester) async {
    await pumpZ(
      tester,
      const _Parent(180),
      size: const Size(360, 640),
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
  });
}
