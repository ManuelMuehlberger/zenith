import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/first_start/gym_step.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'first_start_harness.dart';

/// The step with its answers kept, scrolling.
class _Kept extends StatefulWidget {
  const _Kept(this.start, this.changes);
  final Profile start;
  final List<Profile> changes;

  @override
  State<_Kept> createState() => _KeptState();
}

class _KeptState extends State<_Kept> {
  late var _profile = widget.start;

  @override
  Widget build(BuildContext context) => scrolling(
    GymStep(
      profile: _profile,
      onChanged: (next) {
        widget.changes.add(next);
        setState(() => _profile = next);
      },
    ),
  );
}

Future<List<Profile>> _pump(
  WidgetTester tester, {
  Profile start = const Profile(name: ''),
  Size size = referenceSize,
  double textScale = 1,
  bool dark = false,
}) async {
  final changes = <Profile>[];
  await pumpZ(
    tester,
    _Kept(start, changes),
    size: size,
    textScale: textScale,
    dark: dark,
  );
  await tester.pumpAndSettle();
  return changes;
}

Set<double> _rows(WidgetTester tester) => {
  for (final face in find.byType(PlateFace).evaluate())
    tester.getCenter(find.byWidget(face.widget)).dy,
};

void main() {
  testWidgets('everything is filled in already', (tester) async {
    await _pump(tester);

    for (final text in [
      'You can change this later in Profile.',
      'Weights',
      'kg, tap what you have',
      '50 kg',
      '2:00',
      'Cardio',
      '20',
    ]) {
      expect(find.text(text), findsAtLeast(1), reason: text);
    }
    expect(find.byType(PlateFace), findsNWidgets(7));
  });

  testWidgets('a plate is a switch and the last one stays on', (tester) async {
    final handle = tester.ensureSemantics();
    final changes = await _pump(
      tester,
      start: const Profile(name: '', platesOffKg: [20, 15, 10, 5, 2.5, 1.25]),
    );

    expect(
      tester.getSemantics(find.bySemanticsLabel('25 kg')),
      isSemantics(hasToggledState: true, isToggled: true),
    );
    await tap(tester, '25 kg');
    expect(changes, isEmpty);
    await tap(tester, '20 kg');
    expect(changes.last.platesOffKg, [15, 10, 5, 2.5, 1.25]);
    await tap(tester, '25 kg');
    expect(changes.last.platesOffKg, [15, 10, 5, 2.5, 1.25, 25]);
    handle.dispose();
  });

  testWidgets('pounds have their own plates and dumbbells', (tester) async {
    final changes = await _pump(
      tester,
      start: const Profile(name: '', unit: WeightUnit.lb),
    );

    expect(find.byType(PlateFace), findsNWidgets(6));
    await tap(tester, '45 lb');
    await tap(tester, 'Lower heaviest dumbbell');

    expect(changes.last.platesOffLb, [45]);
    expect(changes.last.platesOffKg, [15]);
    expect(changes.last.dumbbellsLb, [2.5, 5, 90]);
    expect(changes.last.dumbbellsKg, isEmpty);
  });

  testWidgets('the plates take the picked colours', (tester) async {
    await _pump(tester);

    await tap(tester, 'Competition');

    expect(
      tester.widget<PlateFace>(find.byType(PlateFace).first).colours,
      PlateColours.competition,
    );
  });

  for (final (width, rows) in [(390.0, 1), (360.0, 1), (320.0, 2)]) {
    testWidgets('$width wide has the plates in $rows lines', (tester) async {
      await _pump(tester, size: Size(width, 780));

      expect(tester.takeException(), isNull);
      expect(_rows(tester), hasLength(rows));
      for (var i = 0; i < 7; i++) {
        final label = '${['25', '20', '15', '10', '5', '2.5', '1.25'][i]} kg';
        final target = tester.getSize(find.bySemanticsLabel(label));
        expect(target.width, greaterThanOrEqualTo(47.9), reason: label);
        expect(target.height, greaterThanOrEqualTo(48));
      }
    });
  }

  testWidgets('fits 320 wide with large text', (tester) async {
    await _pump(tester, size: const Size(320, 700), textScale: 2);

    expect(tester.takeException(), isNull);
    await expectAccessibleTargets(tester);
  });

  testWidgets('reads in the dark', (tester) async {
    await _pump(tester, dark: true);

    // The numbers on the plates stand on paint, which the check cannot see.
    for (final text in [
      'You can change this later in Profile.',
      'Plate colours',
      'kg, tap what you have',
      'Heaviest dumbbell',
      '2:00',
      'Highest level',
    ]) {
      expectTextsRead(tester, find.text(text));
    }
  });
}
