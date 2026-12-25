import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/home/home_data.dart';
import 'package:zenith/features/home/insight_tiles.dart';
import 'package:zenith/ui/medals.dart';
import 'package:zenith/ui/figure.dart';

import '../../helpers/redesign_checks.dart';
import 'home_harness.dart';

void main() {
  const volume = HomeVolume(sets: 7, byMuscle: {Muscle.chest: 7});
  const best = HomeAward(
    count: 8,
    value: '62.5',
    unit: 'kg',
    kind: AwardKind.record,
    title: 'New best',
    subtitle: 'Romanian deadlift with a very long name',
    label: 'New best. Open achievements',
  );

  Widget tiles({
    HomeAward? award,
    VoidCallback? onVolume,
    VoidCallback? onAward,
  }) => InsightTiles(
    volume: volume,
    shape: FigureShape.female,
    award: award,
    onVolume: onVolume ?? () {},
    onAward: onAward ?? () {},
  );

  Finder volumeTile() =>
      find.bySemanticsLabel('Volume, 7 sets in the last 7 days');

  testWidgets('both open their page and are as high as each other', (
    tester,
  ) async {
    var volumes = 0;
    var awards = 0;
    await pumpPart(
      tester,
      tiles(award: best, onVolume: () => volumes++, onAward: () => awards++),
    );
    final left = tester.getRect(volumeTile());
    final right = tester.getRect(find.bySemanticsLabel(best.label));
    await tester.tap(volumeTile());
    await tester.tap(find.bySemanticsLabel(best.label));

    expect((volumes, awards), (1, 1));
    expect(left.width, 178);
    expect(right.height, left.height);
    expect(
      tester.widget<BodyFigure>(find.byType(BodyFigure)).semanticLabel,
      'Chest 7 sets',
    );
    expect(
      tester.widget<Medal>(find.byType(Medal)).look,
      MedalLook.newBest('62.5', count: 8),
    );
    await expectAccessibleTargets(tester);
  });

  testWidgets('volume alone takes the full width', (tester) async {
    await pumpPart(tester, tiles());

    expect(tester.getSize(volumeTile()).width, 366);
  });

  testWidgets('they stack with large text', (tester) async {
    await pumpPart(
      tester,
      tiles(award: best),
      size: const Size(360, 1400),
      textScale: 2,
    );

    expect(
      tester.getRect(find.bySemanticsLabel(best.label)).top,
      greaterThan(tester.getRect(volumeTile()).bottom),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('milestones have their medals', (tester) async {
    const weeks = HomeAward(
      value: '3',
      unit: 'weeks',
      kind: AwardKind.weeks,
      title: '3 weeks in a row',
      subtitle: 'Today',
      label: 'weeks',
    );
    await pumpPart(tester, tiles(award: weeks));
    expect(tester.widget<Medal>(find.byType(Medal)).look, MedalLook.weeks(3));

    const first = HomeAward(
      value: '1',
      unit: 'workouts',
      kind: AwardKind.workouts,
      title: 'First workout',
      subtitle: 'Today',
      label: 'first',
    );
    await pumpPart(tester, tiles(award: first));
    final tile = tester.getRect(find.bySemanticsLabel('first'));
    expect(
      tester.widget<Medal>(find.byType(Medal)).look,
      MedalLook.workouts(1),
    );
    expect(tester.getTopLeft(find.byType(Medal)).dy - tile.top, 24);
  });
}
