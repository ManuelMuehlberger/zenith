import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/plan/plan_page.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/cover.dart';

import '../../helpers/cover_picture.dart';
import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'plan_harness.dart';

void main() {
  testWidgets('chooses a style and a colour', (tester) async {
    final stores = await pumpPlan(tester);
    await tap(tester, 'Change cover, now Mosaic');

    final choices = tester
        .widgetList<WorkoutCover>(find.byType(WorkoutCover))
        .where((cover) => cover.size == 88);
    expect([for (final cover in choices) cover.corner], List.filled(6, 16));
    await tap(tester, 'Bloom');
    await tap(tester, 'night');

    final plan = pushDayOf(stores);
    expect((plan.style, plan.color), (CoverStyle.bloom, CoverColor.night));
    await tap(tester, 'Done');
    expect(find.bySemanticsLabel('Change cover, now Bloom'), findsOneWidget);
  });

  testWidgets('takes an own picture, changes and removes it', (tester) async {
    final folder = Directory.systemTemp.createTempSync('zenith_cover');
    addTearDown(() => folder.deleteSync(recursive: true));
    var picks = 0;
    Future<String?> pick() async {
      final path = '${folder.path}/cover_${picks++}.bmp';
      writeCoverPicture(path);
      return path;
    }

    final stores = await pumpPlan(
      tester,
      page: PlanPage(planId: 'push-day', pickImage: pick),
    );
    await tap(tester, 'Change cover, now Mosaic');
    await tap(tester, 'night');
    await tap(tester, 'Your own picture');

    expect(pushDayOf(stores).coverImage, 'cover_0.bmp');
    expect(pushDayOf(stores).color, CoverColor.night);
    for (final style in [
      'Mosaic',
      'Rings',
      'Horizon',
      'Bloom',
      'Thread',
      'Braid',
    ]) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(style)),
        isSemantics(isSelected: false),
      );
    }
    await expectAccessibleTargets(tester);

    await tap(tester, 'Change');
    expect(pushDayOf(stores).coverImage, 'cover_1.bmp');
    await tap(tester, 'Remove');
    expect(pushDayOf(stores).coverImage, isNull);

    await tap(tester, 'Your own picture');
    await tap(tester, 'Rings');
    expect(pushDayOf(stores).coverImage, isNull);
    expect(pushDayOf(stores).style, CoverStyle.rings);

    await tap(tester, 'Your own picture');
    await tap(tester, 'Done');
    expect(
      find.bySemanticsLabel('Change cover, now your own picture'),
      findsOneWidget,
    );
    expect(pushDayOf(stores).coverImage, 'cover_3.bmp');
  });

  testWidgets('a picture that cannot be taken changes nothing', (tester) async {
    final stores = await pumpPlan(
      tester,
      page: PlanPage(
        planId: 'push-day',
        pickImage: () async => throw PlatformException(code: 'invalid_image'),
      ),
    );
    await tap(tester, 'Change cover, now Mosaic');
    await tap(tester, 'Your own picture');

    expect(find.text("Couldn't use this picture"), findsOneWidget);
    expect(pushDayOf(stores).coverImage, isNull);
    await endNotes(tester);
  });

  testWidgets('the row of an own picture fits large text', (tester) async {
    final stores = sampleStores();
    final plan = pushDayOf(stores);
    await stores.plans.savePlan(
      WorkoutPlan(
        id: plan.id,
        name: plan.name,
        style: plan.style,
        color: plan.color,
        coverImage: 'cover_gone.jpg',
        exercises: plan.exercises,
      ),
    );
    await pumpPlan(
      tester,
      stores: stores,
      size: const Size(360, 780),
      textScale: 2,
    );
    await tester.ensureVisible(
      find.bySemanticsLabel('Change cover, now your own picture'),
    );
    await tap(tester, 'Change cover, now your own picture');

    expect(tester.takeException(), isNull);
  });

  testWidgets('targets, labels and reduced motion', (tester) async {
    await pumpPlan(tester, calm: true);
    await tap(tester, 'Change cover, now Mosaic');

    expect(tester.hasRunningAnimations, isFalse);
    await expectAccessibleTargets(tester);
  });

  testWidgets('fits large text', (tester) async {
    await pumpPlan(tester, size: const Size(360, 780), textScale: 2);
    await tester.ensureVisible(
      find.bySemanticsLabel('Change cover, now Mosaic'),
    );
    await tap(tester, 'Change cover, now Mosaic');

    expect(tester.takeException(), isNull);
  });

  testWidgets('its colours are those of the cards in dark', (tester) async {
    setPhoneDark(tester);
    await pumpPlan(tester);
    await tap(tester, 'Change cover, now Mosaic');

    final dots = {
      for (final box in tester.widgetList<Container>(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(Container),
        ),
      ))
        if (box.decoration case BoxDecoration(:final color?)) color,
    };
    final looks = CoverTones.dark.looks;
    expect(dots, contains(looks[CoverColor.orange.index].background));
    expect(dots, contains(looks[CoverColor.peach.index].background));
    expectTextsRead(tester, find.byType(BottomSheet));
  });
}
