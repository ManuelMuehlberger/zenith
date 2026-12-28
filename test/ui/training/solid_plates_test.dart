import 'dart:math';
import 'dart:ui' show PictureRecorder;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/solid/solid_canvas.dart';
import 'package:zenith/ui/solid/space.dart';
import 'package:zenith/ui/training/bar_scene.dart';
import 'package:zenith/ui/training/pin_scene.dart';
import 'package:zenith/ui/training/plate_drawings.dart';
import 'package:zenith/ui/training/plate_stack.dart';
import 'package:zenith/ui/training/solid_plates.dart';

import '../../helpers/letters.dart';
import '../../helpers/redesign_checks.dart';

SolidPlates _plates(
  SolidNumbers numbers,
  List<double> load, {
  bool lying = false,
}) => SolidPlates(
  stack: PlateStack(
    wide: (weight) => SolidPlates.wide(weight, WeightUnit.kg, lying: lying),
    room: lying ? PinScene.room : BarScene.room,
  )..show(load, still: true),
  unit: WeightUnit.kg,
  colours: PlateColours.zenith,
  numbers: numbers,
  lying: lying,
);

void main() {
  test('heavier plates are not smaller', () {
    for (final unit in WeightUnit.values) {
      final radii = [
        for (final weight in [2.5, 5.0, 10.0, 25.0, 45.0])
          plateRadius(weight, unit),
      ];
      expect(radii, [...radii]..sort());
    }
  });

  test('a touch finds the plate in front', () {
    final numbers = SolidNumbers();
    addTearDown(numbers.dispose);
    final scene = BarScene(_plates(numbers, [25, 5]));

    // The small plate stands before the middle of the large one.
    final found = {
      for (var x = 0.0; x < 390; x += 6)
        for (var y = 0.0; y < 270; y += 6) scene.plateAt(Offset(x, y)),
    };
    expect(found, {null, 0, 1});
    expect(scene.plateAt(const Offset(2, 2)), isNull);
    final empty = BarScene(_plates(numbers, []));
    expect(empty.plateAt(const Offset(195, 135)), isNull);
  });

  testWidgets('both drawings take no plate and many', (tester) async {
    final numbers = SolidNumbers();
    addTearDown(numbers.dispose);
    final many = [...List.filled(12, 25.0), 20.0, 15.0, 10.0, 5.0, 2.5, 1.25];
    for (final load in [<double>[], many]) {
      for (final PickerDrawing drawing in [
        BarScene(_plates(numbers, load)),
        PinScene(_plates(numbers, load, lying: true), Swing(), height: 240),
      ]) {
        await pumpZ(
          tester,
          CustomPaint(size: Size(280, drawing.height), painter: drawing),
          size: const Size(320, 640),
        );
        expect(tester.takeException(), isNull);
      }
    }
  });

  test('plates that point away are drawn too', () async {
    final numbers = SolidNumbers();
    addTearDown(numbers.dispose);
    final camera = Camera(
      eye: const Vec(0, 0, 12),
      target: const Vec(0, 0, 0),
      focus: 200,
      middle: const Offset(50, 50),
    );
    Future<int> alpha(List<double> load) async {
      final recorder = PictureRecorder();
      _plates(
        numbers,
        load,
      ).paintBehind(SolidCanvas(Canvas(recorder), camera), Pose.turnY(pi));
      final image = await recorder.endRecording().toImage(100, 100);
      final data = (await image.toByteData())!;
      image.dispose();
      return data.getUint8((50 * 100 + 70) * 4 + 3);
    }

    expect(await alpha([]), 0);
    expect(await alpha([25, 10]), 255);
  });

  test('the ring of a plate lies on its face', () {
    final deep = [for (final corner in Parts.hub.corners) corner.z];
    expect(deep.reduce(min), 0);
    expect(deep.reduce(max), lessThan(.03));
  });

  test('a plate shows its ring once the next one is gone', () async {
    final numbers = SolidNumbers();
    addTearDown(numbers.dispose);
    final camera = Camera(
      eye: const Vec(0, 0, 12),
      target: const Vec(0, 0, 0),
      focus: 200,
      middle: const Offset(50, 50),
    );
    final plates = _plates(numbers, [25, 5]);
    Future<int> light() async {
      final recorder = PictureRecorder();
      plates.paint(SolidCanvas(Canvas(recorder), camera), Pose.none);
      final image = await recorder.endRecording().toImage(100, 100);
      final data = (await image.toByteData())!;
      image.dispose();
      return data.getUint8((50 * 100 + 55) * 4);
    }

    plates.stack.show([25]);
    while (plates.stack.all.last.size > .15) {
      plates.stack.step(.2);
    }
    expect(plates.stack.all, hasLength(2));
    // The plate is black, its ring is steel.
    expect(await light(), greaterThan(90));
  });

  test('the clip slides off without a jump', () {
    final solid = SolidCanvas(
      Canvas(PictureRecorder()),
      Camera(
        eye: const Vec(0, 0, 12),
        target: const Vec(0, 0, 0),
        focus: 200,
        middle: const Offset(50, 50),
      ),
    );
    final stack = PlateStack(wide: (_) => .4, room: 3)..show([25], still: true);
    var free = Parts.paintClip(solid, Pose.none, stack);
    expect(free, closeTo(stack.end + .26, 1e-9));

    stack.show([]);
    while (stack.step(.2)) {
      final next = Parts.paintClip(solid, Pose.none, stack);
      expect(next, lessThanOrEqualTo(free));
      expect(free - next, lessThan(.25));
      free = next;
    }
    expect(free, closeTo(0, .05));
  });

  test('rubber is lighter on a dark sheet and made once', () {
    final light = Parts.rubber(PickerTones.light);
    final dark = Parts.rubber(PickerTones.dark);

    expect(dark.green, greaterThan(light.green));
    expect(Parts.rubber(PickerTones.dark), same(dark));
  });

  test('the numbers keep their size while the sheet slides', () {
    final numbers = SolidNumbers();
    addTearDown(numbers.dispose);
    for (final PickerDrawing scene in [
      BarScene(_plates(numbers, [25, 10])),
      PinScene(_plates(numbers, [25, 10], lying: true), Swing(), height: 240),
    ]) {
      Set<Letters> at(double down) =>
          lettersIn((canvas) => scene.draw(canvas, 0), down: down);

      expect(at(0), isNotEmpty);
      expect(at(531.7), at(0));
    }
  });
}
