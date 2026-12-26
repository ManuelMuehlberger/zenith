import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/plan/plan_page.dart';
import 'package:zenith/features/workouts/folder_stack.dart';
import 'package:zenith/features/workouts/workout_card.dart';
import 'package:zenith/features/workouts/workouts_selection.dart';
import 'package:zenith/ui/cover.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'workouts_harness.dart';

Widget _folder(int count, {List<String>? edits}) {
  final exercises = sampleStores().plans.plans.first.exercises;
  return SingleChildScrollView(
    child: FolderStack(
      folder: const PlanFolder(id: 'f', name: 'Travel'),
      plans: [
        for (var i = 0; i < count; i++)
          WorkoutPlan(
            id: '$i',
            name: 'Workout $i',
            style: sampleStores().plans.plans.first.style,
            color: sampleStores().plans.plans.first.color,
            exercises: exercises,
          ),
      ],
      cards: (
        selection: WorkoutsSelection(),
        unit: WeightUnit.kg,
        next: (planId, planned) => planned.sets,
        today: DateTime(2026, 12, 22),
        onStart: (_) {},
        onEdit: (_) {},
        carry: null,
      ),
      onEdit: () => edits?.add('folder'),
    ),
  );
}

double _height(WidgetTester tester) =>
    tester.getSize(find.byType(FolderStack)).height;

void main() {
  testWidgets('empty, it is a pocket that opens to be edited', (tester) async {
    final edits = <String>[];
    await pumpZ(tester, _folder(0, edits: edits));

    expect(find.text('Empty'), findsOneWidget);
    expect(_height(tester), 72);

    await tap(tester, 'Travel, Empty');
    expect(_height(tester), 72);
    await tap(tester, 'Edit folder Travel');
    expect(edits, ['folder']);
    await tap(tester, 'Close Travel');
    expect(control('Edit folder Travel'), findsNothing);
  });

  testWidgets('open, it starts a new workout inside', (tester) async {
    await pumpZ(tester, _folder(0), stores: sampleStores());
    expect(control('New workout in Travel'), findsNothing);
    await tap(tester, 'Travel, Empty');
    await expectAccessibleTargets(tester);

    await tap(tester, 'New workout in Travel');

    expect(tester.widget<PlanPage>(find.byType(PlanPage)).folderId, 'f');
  });

  testWidgets('closed, ten workouts show four edges', (tester) async {
    await pumpZ(tester, _folder(10));

    expect(find.text('10 workouts'), findsOneWidget);
    expect(find.byType(WorkoutCard), findsNWidgets(4));
    expect(find.byType(WorkoutCover), findsNothing);
    // Each edge adds 14 above the pocket.
    expect(_height(tester), 4 * 14 + 72);
    final widths = [
      for (var i = 0; i < 4; i++)
        tester.getSize(find.byType(WorkoutCard).at(i)).width,
    ];
    expect(widths, [350, 360, 370, 380]);
  });

  testWidgets('it opens in place and closes again', (tester) async {
    await pumpZ(tester, _folder(10));
    await tester.tap(control('Travel, 10 workouts'));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();

    expect(find.byType(WorkoutCard), findsNWidgets(10));
    expect(_height(tester), 10 * 76 + 72);
    // The dots are as bold as their drawing, without an override.
    expect(
      tester
          .widgetList<ZGlyph>(find.byType(ZGlyph))
          .where((glyph) => glyph.icon == ZIcon.moreHorizontal)
          .single
          .stroke,
      isNull,
    );
    await tap(tester, 'Workout 3');
    expect(control('Start workout'), findsOneWidget);

    await tap(tester, 'Close Travel');
    expect(find.byType(WorkoutCard), findsNWidgets(4));
    expect(_height(tester), 4 * 14 + 72);
  });

  testWidgets('with large text nothing overflows', (tester) async {
    await pumpZ(tester, _folder(2), size: const Size(360, 780), textScale: 2);
    await tap(tester, 'Travel, 2 workouts');
    expect(tester.takeException(), isNull);
    await expectAccessibleTargets(tester);
  });

  testWidgets('its name and number read on the pocket in dark', (tester) async {
    await pumpZ(tester, inDark(_folder(3)));

    expectTextsRead(
      tester,
      find.ancestor(of: find.text('3 workouts'), matching: find.byType(Wrap)),
    );
  });
}
