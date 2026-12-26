import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/finish/summary_card.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/icons.dart';
import 'package:zenith/ui/press.dart';

import '../../helpers/redesign_checks.dart';

SummaryStats _stats({
  int minutes = 48,
  int sets = 13,
  VoidCallback? onEdit,
  bool inColumns = false,
  String? lifted = '3,834',
}) => SummaryStats(
  minutes: minutes,
  sets: sets,
  lifted: lifted,
  unit: 'kg',
  look: CoverTones.light.looks[3],
  onEditMinutes: onEdit,
  inColumns: inColumns,
);

void main() {
  testWidgets('writes one minute and one set', (tester) async {
    await pumpZ(tester, _stats(minutes: 1, sets: 1));

    expect(find.text('minute'), findsOneWidget);
    expect(find.text('set'), findsOneWidget);
    expect(find.text('kg lifted'), findsOneWidget);

    await pumpZ(tester, _stats(lifted: null));
    expect(find.text('kg lifted'), findsNothing);
  });

  testWidgets('the minutes can be changed', (tester) async {
    var taps = 0;
    await pumpZ(tester, _stats(onEdit: () => taps++));

    await expectAccessibleTargets(tester);
    await tester.tap(find.bySemanticsLabel('Workout time, 48 minutes, change'));

    expect(taps, 1);
  });

  testWidgets('the pencil shows also before it can be tapped', (tester) async {
    await pumpZ(tester, _stats());

    expect(find.byType(ZGlyph), findsOneWidget);
    expect(find.byType(ZTap), findsNothing);
  });

  testWidgets('large text wraps unless it has to stay in a row', (
    tester,
  ) async {
    Future<double> height({required bool inColumns}) async {
      await pumpZ(
        tester,
        SizedBox(
          width: 250,
          child: _stats(onEdit: () {}, inColumns: inColumns),
        ),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      return tester.getSize(find.byType(SummaryStats)).height;
    }

    final row = await height(inColumns: true);
    expect(await height(inColumns: false), greaterThan(row * 1.5));
  });

  testWidgets('a long name ends after two lines', (tester) async {
    await pumpZ(
      tester,
      SizedBox(
        width: 200,
        child: SummaryTitle(
          name: 'Chest, shoulders and a very long afternoon of arms',
          date: 'Tuesday 22 December',
          look: CoverTones.light.looks.first,
        ),
      ),
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
    expect(tester.widget<Text>(find.textContaining('Chest')).maxLines, 2);
  });
}
