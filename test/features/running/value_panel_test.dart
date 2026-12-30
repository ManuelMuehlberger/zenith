import 'package:zenith/ui/close_layer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/plate_machine.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/wording.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/ui/training/number_field.dart';
import 'package:zenith/features/running/set_fields.dart';
import 'package:zenith/features/running/value_panel.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/training.dart';
import 'package:zenith/ui/training/choice_pill.dart';
import 'package:zenith/ui/training/machines/lock_motion.dart';
import 'package:zenith/ui/training/machines/machine_scene.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import '../../helpers/weight_taps.dart';
import 'running_harness.dart';

ZWeightPicker _picker(WidgetTester tester) =>
    tester.widget(find.byType(ZWeightPicker));

Future<void> _open(WidgetTester tester, String field) async {
  await tester.tap(find.bySemanticsLabel(field));
  await tester.pumpAndSettle();
}

final _grid = find.descendant(
  of: find.byType(ValuePanel),
  matching: find.byType(SingleChildScrollView),
);

/// The cell of a number of the grid.
Finder _number(String number) => find
    .ancestor(
      of: find.descendant(
        of: find.byType(ValuePanel),
        matching: find.text(number),
      ),
      matching: find.byType(Container),
    )
    .first;

void _turnReps(WidgetTester tester, double reps) => tester
    .widget<NumberField>(
      find.byWidgetPredicate((w) => w is NumberField && w.label == 'Reps'),
    )
    .onChanged(reps);

/// What moves under a pulling finger.
final _sheet = find
    .descendant(of: find.byType(ValuePanel), matching: find.byType(Material))
    .first;

/// One exercise for each kind of picker.
const _kinds = [
  'Overhead press',
  'Calf raise',
  'Incline dumbbell',
  'Leg press',
  'Pull-up',
];

/// The weight sheet of the exercise [name], which is added if it is not in the
/// workout.
Future<void> _openWeight(
  WidgetTester tester,
  String name, {
  required Size size,
  double textScale = 1,
}) async {
  final page = await Running.pump(
    tester,
    size: size,
    textScale: textScale,
    prepare: (stores) async {
      final info = catalogue(stores, name);
      final exercises = stores.session.current!.exercises;
      if (!exercises.any((e) => e.exercise.id == info.id)) {
        await stores.session.addExercise(info);
      }
    },
  );
  await page.stores.session.selectExercise(page.named(name).id);
  await tester.pumpAndSettle();
  await _open(tester, 'Weight');
}

final _hint = find.text('Swipe, or tap a plate');
final _oneSide = find.widgetWithText(ChoicePill, 'One side');

const _longName = 'Machine Chest Press';

/// The weight sheet of a machine, by default one with a long name, in pounds,
/// on a phone with a status bar and a home bar.
Future<void> _openMachine(
  WidgetTester tester,
  Size size,
  double textScale, {
  required bool plates,
  String name = _longName,
  FakeViewPadding bars = const FakeViewPadding(top: 24, bottom: 24),
}) async {
  // The bars of an iPhone, or of an Android phone that is swiped.
  tester.view.padding = size.width > 380
      ? const FakeViewPadding(top: 47, bottom: 34)
      : bars;
  addTearDown(tester.view.resetPadding);
  final page = await Running.pump(
    tester,
    size: size,
    textScale: textScale,
    prepare: (stores) async {
      await useLb(stores);
      final info = name == _longName
          ? await stores.exercises.create(
              const OwnExerciseDraft(
                name: _longName,
                equipment: Equipment.machine,
              ),
            )
          : catalogue(stores, name);
      await stores.exercises.setLoadsPlates(info.id, plates);
      await stores.session.addExercise(info);
    },
  );
  await page.stores.session.selectExercise(page.named(name).id);
  await tester.pumpAndSettle();
  await _open(tester, 'Weight');
}

final _backdrop = find.byWidgetPredicate(
  (w) => w is CustomPaint && w.painter is BackdropPainter,
);

BackdropPainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(_backdrop).painter! as BackdropPainter;

void main() {
  testWidgets('the weight sheet changes the set at once', (tester) async {
    final page = await Running.pump(tester);

    await _open(tester, 'Weight');
    expect(_picker(tester).equipment, Equipment.barbell);
    expect(_picker(tester).onLoadsPlates, isNull);
    await page.tap('More weight');
    expect(_picker(tester).kg, 42.5);
    await page.tap('Done');
    expect(find.byType(ValuePanel), findsNothing);
    await page.tap('Log set 2');

    expect(page.logged('Overhead press').last.kg, 42.5);
  });

  testWidgets('keeps the tapped plates until minus or plus', (tester) async {
    final page = await Running.pump(tester);
    final id = page.named('Overhead press').id;
    await _open(tester, 'Weight');

    _picker(tester).onPlates!([10]);
    await tester.pumpAndSettle();
    expect(_picker(tester).plates, [10]);
    await page.tap('Less weight');

    expect(page.stores.session.platesOf(id), isNull);
  });

  testWidgets('there is no "Log set" while the sheet is open', (tester) async {
    await Running.pump(tester);
    await _open(tester, 'Reps');

    expect(find.textContaining('Log set'), findsNothing);
    expect(find.byType(NumberField), findsNWidgets(2));
  });

  testWidgets('a number of reps is picked with one tap', (tester) async {
    final page = await Running.pump(tester);

    await _open(tester, 'Reps');
    await expectAccessibleTargets(tester);
    await page.tap('12 reps');

    expect(find.byType(ValuePanel), findsNothing);
    await page.tap('Log set 2');
    expect(page.logged('Overhead press').last.reps, 12);
  });

  testWidgets('reps go up to 50, further down the grid', (tester) async {
    final page = await Running.pump(tester);
    await _open(tester, 'Reps');

    // Three rows and a cut one.
    final view = tester.getRect(_grid);
    expect(tester.getRect(_number('15')).bottom, lessThan(view.bottom));
    expect(tester.getRect(_number('16')).top, lessThan(view.bottom));
    expect(tester.getRect(_number('16')).bottom, greaterThan(view.bottom));
    await page.tap('50 reps');
    await page.tap('Log set 2');

    expect(page.logged('Overhead press').last.reps, 50);
  });

  for (final reps in [1.0, 33.0, 50.0]) {
    testWidgets('the grid opens with $reps in sight', (tester) async {
      await Running.pump(tester);
      _turnReps(tester, reps);
      await tester.pumpAndSettle();
      await _open(tester, 'Reps');

      final view = tester.getRect(_grid);
      final chosen = tester.getRect(_number('${reps.round()}'));
      expect(chosen.top, greaterThanOrEqualTo(view.top));
      expect(chosen.bottom, lessThanOrEqualTo(view.bottom));
    });
  }

  testWidgets('more than 50 reps marks none and shows the end', (tester) async {
    await Running.pump(tester);
    _turnReps(tester, 72);
    await tester.pumpAndSettle();
    await _open(tester, 'Reps');

    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(_number('50')).bottom,
      closeTo(tester.getRect(_grid).bottom, 0.1),
    );
  });

  testWidgets('dragging the grid keeps the sheet and the exercise', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    final open = page.openName;
    await _open(tester, 'Reps');

    // Down at the very top, up, and down again.
    for (final way in [200.0, -300.0, 120.0]) {
      await tester.fling(_grid, Offset(0, way), 1500);
      await tester.pumpAndSettle();
      expect(find.byType(ValuePanel), findsOneWidget);
    }
    expect(page.openName, open);
  });

  testWidgets('50 reps fit 200% text on a narrow phone, without motion', (
    tester,
  ) async {
    await Running.pump(
      tester,
      size: const Size(360, 640),
      textScale: 2,
      calm: true,
    );
    _turnReps(tester, 50);
    await tester.pumpAndSettle();
    await _open(tester, 'Reps');

    expect(tester.takeException(), isNull);
    expect(find.bySemanticsLabel('50 reps'), findsOneWidget);
  });

  testWidgets('on dark the chosen number stays dark on orange', (tester) async {
    setPhoneDark(tester);
    await Running.pump(tester);
    await _open(tester, 'Reps');

    Color? of(String number) => tester
        .widget<Text>(
          find.descendant(
            of: find.byType(ValuePanel),
            matching: find.text(number),
          ),
        )
        .style!
        .color;
    await tester.tap(find.bySemanticsLabel('12 reps'));
    await tester.pumpAndSettle();
    await _open(tester, 'Reps');
    expect(of('12'), ZColors.dark.onAccent);
    expect(of('9'), ZColors.dark.ink);
  });

  testWidgets('a tap beside the card closes it', (tester) async {
    await Running.pump(tester);
    await _open(tester, 'Weight');

    await tester.tapAt(const Offset(4, 110));
    await tester.pumpAndSettle();

    expect(find.byType(ValuePanel), findsNothing);
  });

  testWidgets('the sheet can be pulled down', (tester) async {
    await Running.pump(tester);
    await _open(tester, 'Reps');

    await tester.flingFrom(
      tester.getTopLeft(find.byType(ValuePanel)) + const Offset(60, 8),
      const Offset(0, 200),
      1000,
    );
    await tester.pumpAndSettle();

    expect(find.byType(ValuePanel), findsNothing);
  });

  testWidgets('a short or slanted pull keeps the sheet, which comes back', (
    tester,
  ) async {
    await Running.pump(tester);
    await _open(tester, 'Weight');
    final grabber = tester.getRect(_sheet).topCenter + const Offset(0, 20);
    final top = tester.getTopLeft(_sheet).dy;
    final height = tester.getSize(_sheet).height;

    // A small twitch, a short slow pull and a slant.
    await tester.flingFrom(grabber, const Offset(0, 40), 1500);
    await tester.pumpAndSettle();
    await tester.timedDragFrom(
      grabber,
      Offset(0, height / 3 - 20),
      const Duration(seconds: 2),
    );
    await tester.pumpAndSettle();
    await tester.timedDragFrom(
      grabber - const Offset(150, 0),
      Offset(300, height / 2),
      const Duration(seconds: 2),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ValuePanel), findsOneWidget);
    expect(tester.getTopLeft(_sheet).dy, top);
  });

  testWidgets('the sheet follows the finger and closes from a third', (
    tester,
  ) async {
    await Running.pump(tester);
    await _open(tester, 'Reps');
    final top = tester.getTopLeft(_sheet);
    final height = tester.getSize(_sheet).height;
    final finger = await tester.startGesture(top + const Offset(60, 8));
    await finger.moveBy(const Offset(0, 30));
    await finger.moveBy(
      Offset(0, height / 3 + 2),
      timeStamp: const Duration(seconds: 1),
    );
    await tester.pump();
    expect(
      tester.getTopLeft(_sheet).dy,
      moreOrLessEquals(top.dy + height / 3 + 2, epsilon: 1),
    );
    await finger.up(timeStamp: const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.byType(ValuePanel), findsNothing);
  });

  testWidgets('a machine can be said to take plates', (tester) async {
    final page = await Running.pump(
      tester,
      prepare: (stores) async {
        final machine = await stores.exercises.create(
          const OwnExerciseDraft(name: 'Press', equipment: Equipment.machine),
        );
        await stores.session.addExercise(machine);
      },
    );
    await page.tap('Press');
    await _open(tester, 'Weight');

    _picker(tester).onLoadsPlates!(true);
    await tester.pumpAndSettle();

    expect(_picker(tester).loadsPlates, isTrue);
  });

  for (final tap in weightTaps) {
    testWidgets('one tap on ${tap.exercise} logs ${tap.to} ${tap.unit.name}', (
      tester,
    ) async {
      final kg = tap.from / weightIn(1, tap.unit);
      final page = await Running.pump(
        tester,
        variant: SampleVariant.full,
        prepare: (stores) async {
          if (tap.unit == WeightUnit.lb) await useLb(stores);
          final info = catalogue(stores, tap.exercise);
          if (tap.exercise == 'Leg press') {
            await stores.exercises.setLoadsPlates(info.id, true);
          }
          await stores.session.start(
            WorkoutPlan(
              id: 'one',
              name: 'One',
              style: CoverStyle.rings,
              color: CoverColor.peach,
              exercises: [
                PlannedExercise(
                  id: 'one-1',
                  exercise: info,
                  way: WeightWay.fixed,
                  restSeconds: 0,
                  sets: [SetEntry.strength(reps: 8, kg: kg)],
                ),
              ],
            ),
          );
        },
      );
      await _open(tester, 'Weight');

      await tap.make(tester);
      await page.tap('Done');
      await page.tap('Log set 1');

      final logged = page.logged(tap.exercise).single.kg;
      expect(logged, closeTo(tap.to / weightIn(1, tap.unit), 1e-9));
    });
  }

  for (final (size, textScale) in [
    (const Size(390, 844), 1.0),
    (const Size(390, 844), 1.35),
    (const Size(360, 740), 1.0),
    (const Size(360, 740), 1.35),
  ]) {
    for (final plates in [false, true]) {
      testWidgets('a machine ${plates ? 'with plates' : 'with a stack'} shows '
          'all of its sheet at ${size.width.round()} and $textScale', (
        tester,
      ) async {
        await _openMachine(tester, size, textScale, plates: plates);

        final view = tester.getRect(_grid);
        expect(
          tester.getRect(plates ? _oneSide : _hint).bottom,
          lessThanOrEqualTo(view.bottom),
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final name in ['Overhead press', 'Pull-up', 'Incline dumbbell']) {
    testWidgets('$name shows all of its sheet on a small phone', (
      tester,
    ) async {
      await _openWeight(tester, name, size: const Size(360, 740));

      expect(
        tester.getSize(find.byType(ZWeightPicker)).height,
        lessThanOrEqualTo(tester.getSize(_grid).height),
      );
    });
  }

  testWidgets('above a bar with three buttons the plate buttons are whole', (
    tester,
  ) async {
    await _openMachine(
      tester,
      const Size(360, 740),
      1,
      plates: true,
      // As on an Android phone with a camera in the status bar.
      bars: const FakeViewPadding(top: 52, bottom: 48),
    );

    final view = tester.getRect(_grid);
    final plate = find.bySemanticsLabel(RegExp('Add .* 45 lb'));
    expect(tester.getRect(plate).bottom, lessThanOrEqualTo(view.bottom));
    expect(tester.getRect(_oneSide).center.dy, closeTo(view.bottom, 23));
  });

  testWidgets('a stack below a "Best" line shows all of its sheet', (
    tester,
  ) async {
    await _openMachine(
      tester,
      const Size(360, 740),
      1.35,
      plates: false,
      name: 'Calf raise',
    );

    expect(find.textContaining('Best'), findsOneWidget);
    expect(
      tester.getRect(_hint).bottom,
      lessThanOrEqualTo(tester.getRect(_grid).bottom),
    );
  });

  testWidgets('a sheet that has to scroll cuts its first control in half', (
    tester,
  ) async {
    await _openMachine(tester, const Size(360, 740), 2, plates: false);

    final view = tester.getRect(_grid);
    final pill = tester.getRect(find.widgetWithText(ChoicePill, 'Exact'));
    expect(pill.center.dy, closeTo(view.bottom, 1));
  });

  testWidgets('opening the sheet in lb changes nothing', (tester) async {
    final page = await Running.pump(tester, prepare: useLb);

    await _open(tester, 'Weight');
    await page.tap('Done');
    await page.tap('Log set 2');

    expect(page.logged('Overhead press').last.kg, 40);
  });

  testWidgets('fits 200% text on a small phone', (tester) async {
    final page = await Running.pump(
      tester,
      size: const Size(360, 640),
      textScale: 2,
    );

    await _open(tester, 'Weight');
    expect(tester.takeException(), isNull);
    await page.tap('Done');
    await _open(tester, 'Reps');
    expect(tester.takeException(), isNull);
  });

  testWidgets('an odd dumbbell is added over the workout', (tester) async {
    await _openWeight(tester, 'Incline dumbbell', size: referenceSize);
    final semantics = tester.ensureSemantics();

    await _open(tester, 'Your dumbbells');
    // Over the panel, which stays.
    expect(find.byType(ZWeightPicker), findsOneWidget);
    await _open(tester, 'Add');
    // The one of the new sheet.
    await tester.tap(find.text('Done').last);
    await tester.pumpAndSettle();
    expect(find.byType(DumbbellSizes), findsNothing);
    expect(_picker(tester).dumbbells!.own, [28.5]);
    for (var i = 0; i < 4; i++) {
      await _open(tester, 'More weight');
    }

    // From 22: 24, 26, 28, 28.5.
    expect(_picker(tester).kg, 28.5);
    semantics.dispose();
  });

  testWidgets('two taps of a plate stay two plates', (tester) async {
    final page = await Running.pump(tester);
    final id = page.named('Overhead press').id;
    await _open(tester, 'Weight');

    await page.tap('Add two 5 kg plates');
    await page.tap('Add two 5 kg plates');

    expect(_picker(tester).kg, 60);
    expect(page.stores.session.platesOf(id), [10, 5, 5]);
  });

  for (final name in _kinds) {
    testWidgets('$name leaves the fields in sight and "Done" in reach', (
      tester,
    ) async {
      await _openWeight(tester, name, size: referenceSize);

      expect(tester.takeException(), isNull);
      expect(
        tester.getBottomLeft(find.byType(SetFields)).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(ValuePanel)).dy),
      );
      expect(
        tester.getBottomLeft(find.text('Done')).dy,
        lessThanOrEqualTo(referenceSize.height),
      );
    });
  }

  for (final (size, textScale) in [
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 1.3),
    (const Size(360, 640), 1.0),
    (const Size(360, 640), 1.3),
  ]) {
    for (final name in _kinds) {
      testWidgets('$name at ${size.width.round()} × ${size.height.round()} and '
          '$textScale keeps the fields of the card free', (tester) async {
        await _openWeight(tester, name, size: size, textScale: textScale);

        expect(tester.takeException(), isNull);
        final sheet = tester.getRect(find.byType(ValuePanel));
        expect(
          tester.getBottomLeft(find.byType(SetFields)).dy,
          lessThanOrEqualTo(sheet.top),
        );
        expect(
          tester.getBottomLeft(find.text('Done')).dy,
          lessThanOrEqualTo(size.height),
        );
        // The picker keeps enough room to be scrolled.
        final picker = find.descendant(
          of: find.byType(ValuePanel),
          matching: find.byType(SingleChildScrollView),
        );
        expect(tester.getSize(picker.first).height, greaterThan(40));
      });
    }
  }

  testWidgets('the small weights of a stack are seen on 844 high', (
    tester,
  ) async {
    await _openWeight(tester, 'Calf raise', size: referenceSize);

    final picker = find.descendant(
      of: find.byType(ValuePanel),
      matching: find.byType(SingleChildScrollView),
    );
    expect(
      tester.getBottomLeft(find.text('Exact')).dy,
      lessThanOrEqualTo(tester.getBottomLeft(picker.first).dy),
    );
  });

  testWidgets('a barbell cannot go below a light bar', (tester) async {
    final page = await Running.pump(tester);
    await _open(tester, 'Weight');

    for (var i = 0; i < 20; i++) {
      await page.tap('Less weight');
    }

    expect(_picker(tester).kg, 5);
  });

  testWidgets('the plates switch of a machine is seen on 844 high', (
    tester,
  ) async {
    await _openWeight(tester, 'Calf raise', size: referenceSize);

    final picker = find.descendant(
      of: find.byType(ValuePanel),
      matching: find.byType(SingleChildScrollView),
    );
    expect(
      tester.getBottomLeft(find.text('This machine takes plates')).dy,
      lessThanOrEqualTo(tester.getBottomLeft(picker.first).dy),
    );
  });

  testWidgets('the sheet slides in and out with the darkening', (tester) async {
    await Running.pump(tester);
    final height = tester.getSize(find.byType(CloseLayerHost).last).height;
    double top() => tester
        .getRect(
          find
              .descendant(
                of: find.byType(ValuePanel),
                matching: find.byType(Material),
              )
              .first,
        )
        .top;
    double darkness() => _painter(tester).shown.value;
    await _open(tester, 'Weight');
    final open = top();
    expect(darkness(), 1);

    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(darkness(), inExclusiveRange(0, 1));
    expect(top(), inExclusiveRange(open, height));

    await tester.pumpAndSettle();
    expect(_backdrop, findsNothing);
    expect(find.byType(ValuePanel), findsNothing);
  });

  testWidgets('a machine goes into its lock once the sheet is up', (
    tester,
  ) async {
    await _openWeight(tester, 'Leg press', size: const Size(390, 844));
    LockMotion lock() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<MachineScene>()
        .single
        .motion;
    expect(lock().part(0, 1), 1);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Weight'));
    await tester.pump();
    await tester.pump();
    final open = lock().part(0, 1);
    await tester.pump(const Duration(milliseconds: 200));
    expect(_painter(tester).shown.value, inExclusiveRange(0, 1));
    expect(lock().part(0, 1), open);

    await tester.pumpAndSettle();
    expect(lock().part(0, 1), 1);
  });

  testWidgets('a number picked for a coming set is stored', (tester) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await page.tap('Set 3, 40 kg × 6');
    await tester.tap(find.bySemanticsLabel('Reps').last);
    await tester.pumpAndSettle();

    await tester.tap(_number('10'));
    await tester.pumpAndSettle();

    final sets = page.named('Overhead press').sets;
    expect((sets[2].planned.reps, sets[2].hasOwnReps), (10, true));
    expect(page.stores.session.draftOf(sets[1]), isNull);
    semantics.dispose();
  });

  Future<Running> rowing(WidgetTester tester, {int level = 8}) async {
    final page = await Running.pump(
      tester,
      variant: SampleVariant.full,
      prepare: (stores) => stores.session.start(
        cardioPlan(catalogue(stores, 'Rowing machine'), level: level),
      ),
    );
    await _open(tester, 'Level');
    return page;
  }

  int shown(WidgetTester tester) =>
      tester.widget<ZLevelKnob>(find.byType(ZLevelKnob)).level;

  testWidgets('the level is a knob, which changes it at once', (tester) async {
    final page = await rowing(tester);
    await expectAccessibleTargets(tester);
    final semantics = tester.ensureSemantics();

    tester.semantics.increase(find.semantics.byLabel('Level knob'));
    await tester.pumpAndSettle();
    expect(shown(tester), 9);
    await page.tap('Higher level');
    await page.tap('Higher level');
    await page.tap('Lower level');

    expect(find.byType(ValuePanel), findsOneWidget);
    expect(shown(tester), 10);
    semantics.dispose();
    await page.tap('Done');
    expect(find.byType(ValuePanel), findsNothing);
    await page.tap('Start');
    await page.pass(const Duration(seconds: 30));
    await page.tap('Done');
    expect(page.logged('Rowing machine').single.level, 10);
  });

  testWidgets('the knob leaves a running clock alone', (tester) async {
    final page = await rowing(tester);
    await page.tap('Done');
    await page.tap('Start');
    await page.pass(const Duration(seconds: 30));
    await _open(tester, 'Level');

    await page.tap('Higher level');
    await page.pass(const Duration(seconds: 10));

    expect(page.stores.session.cardio!.runningSince, isNotNull);
    expect(find.text('0:40'), findsWidgets);
  });

  testWidgets('plus ends at the highest, minus at 1', (tester) async {
    final page = await rowing(tester, level: 20);
    await page.tap('Higher level');
    expect(shown(tester), 20);

    for (var i = 0; i < 2; i++) {
      await page.tap('Lower level');
    }
    expect(shown(tester), 18);
  });

  testWidgets('the knob fits 200% text on a small phone', (tester) async {
    await Running.pump(
      tester,
      variant: SampleVariant.full,
      size: const Size(360, 640),
      textScale: 2,
      prepare: (stores) => stores.session.start(
        cardioPlan(catalogue(stores, 'Rowing machine'), level: 8),
      ),
    );
    await _open(tester, 'Level');

    expect(tester.takeException(), isNull);
    expect(find.text('Done').hitTestable(), findsOneWidget);
  });
}
