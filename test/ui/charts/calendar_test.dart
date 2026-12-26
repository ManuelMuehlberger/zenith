import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/charts/calendar.dart';

import '../../helpers/redesign_checks.dart';

ZCalendar _month(
  int year,
  int month, {
  ValueChanged<DateTime>? onTap,
  List<int> days = const [],
  int today = 1,
  bool compact = false,
}) => ZCalendar(
  compact: compact,
  from: DateTime(year, month),
  to: DateTime(year, month + 1, 0),
  today: DateTime(year, month, today),
  days: [
    for (final day in days)
      ZCalendarDay(
        date: DateTime(year, month, day, 18),
        cover: const SizedBox.square(dimension: 42),
        label: 'Push day $day',
      ),
  ],
  onTap: onTap ?? (_) {},
);

/// The column of a day, from 0 for Monday.
int _column(WidgetTester tester, String day) {
  final left = tester.getTopLeft(find.byType(ZCalendar)).dx;
  final width = tester.getSize(find.byType(ZCalendar)).width / 7;
  return (tester.getCenter(find.text(day)).dx - left) ~/ width;
}

void main() {
  testWidgets('a day with a workout can be tapped', (tester) async {
    DateTime? tapped;
    await pumpZ(
      tester,
      _month(2026, 12, days: [16], onTap: (date) => tapped = date),
    );

    await tester.tap(find.bySemanticsLabel('Push day 16'));

    expect(tapped, DateTime(2026, 12, 16, 18));
    expect(find.text('16'), findsNothing);
    expect(find.bySemanticsLabel('1 workout'), findsOneWidget);
  });

  // February 2027 starts on a Monday, November 2026 on a Sunday.
  for (final (year, month, weeks, firstColumn) in [
    (2027, 2, 4, 0),
    (2026, 12, 5, 1),
    (2026, 11, 6, 6),
  ]) {
    testWidgets('$month/$year has $weeks weeks from Monday', (tester) async {
      await pumpZ(tester, _month(year, month, today: 2));

      expect(tester.getSize(find.byType(ZCalendar)).height, 22 + weeks * 48);
      expect(_column(tester, '1'), firstColumn);
    });
  }

  testWidgets('a compact month has rows of 44', (tester) async {
    await pumpZ(tester, _month(2026, 12, today: 2, compact: true));

    final weekdays = tester.getSize(find.text('Mon')).height;
    expect(
      tester.getSize(find.byType(ZCalendar)).height,
      closeTo(weekdays + 5 * 44, 0.01),
    );
  });

  testWidgets('the cover of today has a ring', (tester) async {
    await pumpZ(tester, _month(2026, 12, days: [16, 17], today: 16));

    Finder ring(String label) => find.descendant(
      of: find.bySemanticsLabel(label),
      matching: find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.foregroundPainter != null,
      ),
    );
    expect(ring('Push day 16'), findsOneWidget);
    expect(ring('Push day 17'), findsNothing);
  });

  testWidgets('weeks start on Monday where Sunday is first', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await pumpZ(tester, _month(2026, 12, today: 2));

    expect(find.text('Mon'), findsOneWidget);
    expect(
      tester.getCenter(find.text('Mon')).dx,
      lessThan(tester.getCenter(find.text('Sun')).dx),
    );
    expect(_column(tester, '7'), 0);
  });

  testWidgets('clock changes keep every day once', (tester) async {
    await pumpZ(tester, _month(2027, 3, today: 2));

    for (var day = 3; day <= 31; day++) {
      expect(find.text('$day'), findsOneWidget);
    }
  });

  testWidgets('targets are large enough on a narrow phone', (tester) async {
    await pumpZ(
      tester,
      _month(2026, 12, days: [16]),
      size: const Size(360, 700),
    );

    await expectAccessibleTargets(tester);
  });

  testWidgets('large text fits', (tester) async {
    await expectFitsLargeText(tester, _month(2026, 12, days: [16], today: 22));
  });

  testWidgets('a gold day has a frame around its cover', (tester) async {
    for (final dark in [false, true]) {
      await pumpZ(
        tester,
        ZCalendar(
          from: DateTime(2026, 12),
          to: DateTime(2026, 12, 31),
          today: DateTime(2026, 12, 19),
          days: [
            ZCalendarDay(
              date: DateTime(2026, 12, 19),
              cover: const SizedBox.square(key: Key('cover'), dimension: 38),
              gold: true,
            ),
          ],
          onTap: (_) {},
        ),
        dark: dark,
      );
      await tester.pumpAndSettle();

      final frame = tester.widget<Container>(
        find
            .ancestor(
              of: find.byKey(const Key('cover')),
              matching: find.byType(Container),
            )
            .first,
      );
      expect((frame.decoration! as BoxDecoration).gradient, ZColors.light.gold);
    }
  });
}
