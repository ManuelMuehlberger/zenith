import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/volume_focus.dart';
import 'package:zenith/features/home/home_data.dart';
import 'package:zenith/features/home/insight_tiles.dart';
import 'package:zenith/features/home/volume_figure.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/awards.dart';
import 'package:zenith/ui/medals.dart';
import 'package:zenith/ui/figure.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'home_harness.dart';

void main() {
  const volume = HomeVolume(reps: 7, byMuscle: {Muscle.chest: 7});
  final best = HomeAward(
    heading: 'New best',
    title: 'Romanian deadlift with a very long name',
    subtitle: '62.5 kg, today',
    look: MedalLook.newBest('62.5', count: 8),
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
      find.bySemanticsLabel('Volume, 7 reps in the last 7 days');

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
    final body = tester.widget<VolumeFigure>(find.byType(VolumeFigure));
    expect(body.view, VolumeView.whole);
    expect(body.tones, {Muscle.chest: MuscleTone.strong});
    expect(tester.getSemantics(volumeTile()).value, 'Chest 7 reps');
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

  testWidgets('a close view says its part and its reps', (tester) async {
    for (final (view, reps, words, said) in [
      (
        VolumeView.front,
        25,
        'upper body, 7 days',
        '25 reps for the upper body',
      ),
      (VolumeView.legsBack, 1, 'legs, 7 days', '1 rep for legs'),
    ]) {
      await pumpPart(
        tester,
        InsightTiles(
          volume: HomeVolume(
            reps: 39,
            byMuscle: const {Muscle.chest: 7},
            focus: (view: view, partReps: reps),
          ),
          shape: FigureShape.male,
          onVolume: () {},
          onAward: () {},
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(words), findsOneWidget);
      expect(find.text(reps == 1 ? '1 rep' : '$reps reps'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Volume, $said in the last 7 days'),
        findsOneWidget,
      );
    }
  });

  testWidgets('the body does not start over when a medal tile comes', (
    tester,
  ) async {
    const close = HomeVolume(
      reps: 7,
      byMuscle: {Muscle.chest: 7},
      focus: (view: VolumeView.front, partReps: 7),
    );
    Widget beside(HomeAward? award) => InsightTiles(
      volume: close,
      shape: FigureShape.female,
      award: award,
      onVolume: () {},
      onAward: () {},
    );
    await pumpPart(tester, beside(null));
    await tester.pumpAndSettle();
    final state = tester.state(find.byType(VolumeFigure));

    await pumpPart(tester, beside(best));
    await tester.pump();

    expect(tester.state(find.byType(VolumeFigure)), same(state));
  });

  testWidgets('the next medal is a ring on white', (tester) async {
    const next = HomeAward(
      heading: 'Next medal',
      title: '7 weeks in a row',
      subtitle: '1 to go',
      open: Award(
        kind: AwardKind.weeks,
        title: '7 weeks in a row',
        value: '7',
        unit: 'weeks in a row',
        caption: '6 of 7',
        progress: 6 / 7,
        stripes: 7,
      ),
    );
    await pumpPart(tester, tiles(award: next));

    final ring = tester.widget<OpenMedal>(find.byType(OpenMedal));
    expect((ring.unit, ring.size, ring.stripes), ('weeks', 112, 7));
    expect(find.byType(Medal), findsNothing);
    expect(
      find.bySemanticsLabel(
        'Next medal, 7 weeks in a row, 1 to go. Open achievements',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the longest next medal is not cut', (tester) async {
    const name = 'Three quarters of your body weight';
    for (final width in [360.0, 390.0]) {
      for (final scale in [1.0, 1.29, 2.0]) {
        await pumpPart(
          tester,
          tiles(
            award: const HomeAward(
              heading: 'Next medal',
              title: name,
              subtitle: '12.5 kg to go',
              open: Award(
                kind: AwardKind.bodyWeight,
                title: name,
                value: '0.75×',
                caption: '',
              ),
            ),
          ),
          size: Size(width, 700),
          textScale: scale,
        );
        final words = tester.renderObject<RenderParagraph>(find.text(name));
        expect(words.didExceedMaxLines, isFalse, reason: '$width, $scale');
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('a long name is not cut when the text is a little larger', (
    tester,
  ) async {
    const name = 'Incline Dumbbell Press';
    for (final width in [360.0, 390.0, 412.0]) {
      for (final scale in [1.0, 1.15, 1.29]) {
        await pumpPart(
          tester,
          tiles(
            award: HomeAward(
              heading: 'New best',
              title: name,
              subtitle: '92 kg, today',
              look: MedalLook.newBest('92', count: 2),
            ),
          ),
          size: Size(width, 700),
          textScale: scale,
        );
        final words = tester.renderObject<RenderParagraph>(find.text(name));
        expect(words.didExceedMaxLines, isFalse, reason: '$width, $scale');
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('its words read on every medal ground in dark', (tester) async {
    for (final look in [
      MedalLook.newBest('62.5', count: 8),
      MedalLook.weeks(3),
      MedalLook.lifted('100', step: 1),
    ]) {
      final award = HomeAward(
        heading: 'New medal',
        title: 'A medal',
        subtitle: 'today',
        look: look,
      );
      await pumpPart(tester, inDark(tiles(award: award)));

      final tile = find.bySemanticsLabel(award.label);
      expect(
        groundsOf(tester, find.text('A medal')),
        look.ground.colorsIn(MedalTones.dark),
      );
      expectTextsRead(tester, tile);
      expectIconsRead(tester, tile);
    }
  });
}
