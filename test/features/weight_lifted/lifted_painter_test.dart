import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/weight_lifted/lifted_painter.dart';
import 'package:zenith/features/weight_lifted/lifted_scene.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/lifted/lifted_picture.dart';

import '../../helpers/redesign_checks.dart';
import 'lifted_harness.dart';

const _ink = Color(0xFF141515);

LiftedView _view(LiftedScene scene) {
  if (scene.day) return (scene: scene, water: null);
  final (:picture, :around, :drops) = scene.water(1, LiftedTones.light);
  return (
    scene: scene,
    water: drawLiftedPicture(picture, around: around, drops: drops),
  );
}

/// The colours at some places of the card, [t] on the way.
Future<List<Color>> _colors(
  LiftedView? from,
  LiftedView to,
  double t,
  List<Offset> places,
) async {
  final size = Size(to.scene.width, to.scene.height);
  final recorder = ui.PictureRecorder();
  LiftedPainter(
    from: from,
    to: to,
    move: AlwaysStoppedAnimation(t),
    sky: SunTones.light,
    ink: _ink,
  ).paint(Canvas(recorder), size);
  final image = await recorder.endRecording().toImage(
    size.width.round(),
    size.height.round(),
  );
  final data = (await image.toByteData())!;
  Color at(Offset place) {
    final i = (place.dy.round() * image.width + place.dx.round()) * 4;
    final rgba = data.buffer.asUint8List(i, 4);
    return Color.fromARGB(rgba[3], rgba[0], rgba[1], rgba[2]);
  }

  return [for (final place in places) at(place)];
}

void main() {
  setUpAll(loadZenithFonts);
  final week = liftedScene(Timeframe.days7, liftedMonths);
  final long = liftedScene(Timeframe.months6, liftedMonths);

  testWidgets('the day opens around the sun, with no colour in between', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final sun = long.hill!.sun;
      // Beside the words, high above the sun and far from it.
      final corner = Offset(week.width - 4, 60);
      final near = Offset(sun.dx, week.lineTop + 34);
      final (night, day) = (_view(week), _view(long));
      Future<List<Color>> at(double t) =>
          _colors(night, day, t, [near, corner]);
      expect(await at(0), isNot(contains(SunTones.light.sky)));
      final middle = await at(0.5);
      expect(middle.first, SunTones.light.sky);
      expect(middle.last, isNot(SunTones.light.sky));
      expect(await at(1), [SunTones.light.sky, SunTones.light.sky]);
    });
  });

  testWidgets('the rows of the wall become the layers of the hill', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final hill = long.hill!;
      Offset inLayer(MountainLayer layer) => Offset(
        200,
        (hill.edgeAt(layer.index, 200) + hill.edgeAt(layer.index - 1, 200)) / 2,
      );
      final layers = [MountainLayer.legs, MountainLayer.chest];
      // Just before the end it looks like the end, so that nothing jumps.
      for (final t in [0.999, 1.0]) {
        expect(
          await _colors(_view(week), _view(long), t, [
            for (final layer in layers) inLayer(layer),
          ]),
          [for (final layer in layers) SunPalette.layers[layer.index]],
        );
      }
    });
  });

  testWidgets('a chosen block keeps its colour, the others step back', (
    tester,
  ) async {
    await tester.runAsync(() async {
      Offset middleOf(String id) =>
          week.blocks.singleWhere((block) => block.id == id).rect.center;
      final places = [middleOf('Bench press'), middleOf('Squat')];
      final chest = LiftedPalette.blocks[MountainLayer.chest.index].first;
      final legs = LiftedPalette.blocks[MountainLayer.legs.index].first;
      expect(await _colors(null, _view(week), 1, places), [chest, legs]);
      final chosen = await _colors(
        null,
        _view(week.picked(const BlockPick('Bench press'))),
        1,
        places,
      );
      expect(chosen.first, chest);
      expect(chosen.last, isNot(legs));
    });
  });
}
