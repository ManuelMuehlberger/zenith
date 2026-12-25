import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/home/home_data.dart';
import 'package:zenith/features/home/open_calendar.dart';
import 'package:zenith/features/home/workouts_card.dart';
import 'package:zenith/ui/charts.dart';

import '../../helpers/redesign_checks.dart';
import 'home_harness.dart';

void main() {
  Future<List<String>> pump(
    WidgetTester tester, {
    double before = 0,
    Size size = tall,
    bool calm = false,
    double covered = 0,
  }) async {
    final opened = <String>[];
    await pumpZ(
      tester,
      ListView(
        children: [
          SizedBox(height: before),
          MediaQuery(
            data: MediaQueryData(
              disableAnimations: calm,
              padding: EdgeInsets.only(bottom: covered),
            ),
            child: WorkoutsCard(
              today: today,
              history: sample().history.workouts,
              onWorkout: opened.add,
              onHistory: () {},
            ),
          ),
          SizedBox(height: 40 + covered),
        ],
      ),
      stores: sample(),
      size: size,
      calm: calm,
    );
    return opened;
  }

  testWidgets('it shows three months and the last workout', (tester) async {
    final opened = await pump(tester);

    expect(tester.getSize(find.byType(DotMonths)).width, 366 + 24 - 36);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel(RegExp('^Workouts from')))
          .value,
      matches(r'^October, \d+ workouts, November, \d+ workouts, December, '),
    );
    await tester.tap(find.bySemanticsLabel('Leg day, Yesterday, 56 min'));
    expect(opened, [sample().history.workouts.first.id]);
    await expectAccessibleTargets(tester);
  });

  testWidgets('it opens in place and closes again', (tester) async {
    await pump(tester);
    await tester.tap(_open());
    await tester.pumpAndSettle();
    expect(find.byType(OpenCalendar), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('November, 11 workouts'));
    await tester.pump();
    expect(
      find.bySemanticsLabel(RegExp(r'^Monday 30 November')),
      findsOneWidget,
    );
    await tester.tap(find.bySemanticsLabel('Close'));
    await tester.pump();
    expect(find.byType(DotMonths), findsOneWidget);
  });

  testWidgets('the opened card scrolls into view', (tester) async {
    await pump(tester, before: 500, size: const Size(390, 844));
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    await tester.tap(_open());
    await tester.pumpAndSettle();

    expect(position.pixels, greaterThan(0));
    expect(
      tester.getRect(find.byType(OpenCalendar)).bottom,
      lessThanOrEqualTo(844),
    );
    expect(tester.getRect(find.byType(OpenCalendar)).top, greaterThan(0));
  });

  testWidgets('it stays clear of what covers the page', (tester) async {
    await pump(
      tester,
      before: 500,
      size: const Size(390, 844),
      calm: true,
      covered: 90,
    );
    await tester.tap(_open());
    await tester.pump();
    await tester.pump();

    expect(
      tester.getRect(find.byType(OpenCalendar)).bottom,
      lessThanOrEqualTo(844 - 90),
    );
  });

  testWidgets('with reduced motion it is there at once', (tester) async {
    await pump(tester, before: 500, size: const Size(390, 844), calm: true);
    await tester.tap(_open());
    await tester.pump();
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
    expect(
      tester.getRect(find.byType(OpenCalendar)).bottom,
      lessThanOrEqualTo(844),
    );
  });

  testWidgets('the closed card reads out the gold day', (tester) async {
    await pumpZ(
      tester,
      WorkoutsCard(
        today: today,
        history: sample().history.workouts,
        goldDay: GoldDay(day: DateTime(2026, 12, 19), number: 50),
        onWorkout: (_) {},
        onHistory: () {},
      ),
      stores: sample(),
    );

    expect(
      tester
          .getSemantics(find.bySemanticsLabel(RegExp('^Workouts from')))
          .value,
      endsWith('50 workouts on Saturday 19 December'),
    );
  });
}

Finder _open() => find.bySemanticsLabel(RegExp('Open the calendar'));
