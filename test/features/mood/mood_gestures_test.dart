import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/mood.dart';
import 'package:zenith/features/mood/mood_gestures.dart';
import 'package:zenith/features/mood/mood_layout.dart';
import 'package:zenith/features/mood/mood_view.dart';

import '../../helpers/mood_history.dart';
import '../../helpers/redesign_checks.dart';

final _all = moodList([(6, 2), (0, 4)]);
final _layout = floatLayout(
  moodSpan(Timeframe.days7, _all, first: _all.first.at, today: moodToday),
  _all,
  300,
);

Future<(MoodView, ScrollController)> _pump(
  WidgetTester tester, {
  bool enabled = true,
}) async {
  final view = MoodView();
  final scroll = ScrollController();
  await pumpZ(
    tester,
    ListView(
      controller: scroll,
      children: [
        Align(
          alignment: Alignment.topLeft,
          child: MoodGestures(
            layout: _layout,
            view: view,
            enabled: enabled,
            label: 'Picture',
            child: const SizedBox(width: 300, height: 300),
          ),
        ),
        const SizedBox(height: 1000),
      ],
    ),
  );
  return (view, scroll);
}

void main() {
  testWidgets('a tap and a sideways drag pick columns', (tester) async {
    final (view, _) = await _pump(tester);
    final box = tester.getRect(find.byType(MoodGestures));

    await tester.tapAt(box.topLeft + const Offset(5, 100));
    expect(view.pick!.from, DateTime(2026, 12, 16));

    await tester.dragFrom(
      box.topLeft + const Offset(5, 100),
      const Offset(280, 0),
    );
    expect(view.pick!.from, DateTime(2026, 12, 22));
  });

  testWidgets('a drag up or down scrolls the page', (tester) async {
    final (view, scroll) = await _pump(tester);

    await tester.drag(find.byType(MoodGestures), const Offset(0, -200));
    await tester.pumpAndSettle();

    expect(scroll.offset, greaterThan(0));
    expect(view.pick, isNull);
  });

  testWidgets('does nothing with a single mood', (tester) async {
    final (view, _) = await _pump(tester, enabled: false);

    await tester.tap(find.byType(MoodGestures));

    expect(view.pick, isNull);
  });
}
