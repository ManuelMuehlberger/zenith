import 'dart:ui' show PictureRecorder;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/solid/mesh.dart';
import 'package:zenith/ui/solid/light.dart';
import 'package:zenith/ui/solid/solid_canvas.dart';
import 'package:zenith/ui/solid/space.dart';

import '../../helpers/redesign_checks.dart';
import '../../helpers/letters.dart';

final _camera = Camera(
  eye: const Vec(0, 2, 10),
  target: const Vec(0, 0, 0),
  focus: 200,
  middle: const Offset(100, 100),
);

class _Solids extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final solid = SolidCanvas(canvas, _camera);
    final meshes = [
      Mesh.turned(const [(.5, -.2, 0), (.5, .2, .05), (0, .2, 0)]),
      Mesh.block(1, 1, 1),
      Mesh.ring(.5, .1, high: 1.5),
    ];
    for (final mesh in meshes) {
      solid.solid(mesh, Pose.turnY(.5), Stuff(Color(0xFF808080)));
    }
    canvas.drawPath(solid.shade(Pose.none, 1, -1), Paint());
  }

  @override
  bool shouldRepaint(_Solids old) => false;
}

void main() {
  testWidgets('every kind of solid can be drawn', (tester) async {
    await pumpZ(
      tester,
      CustomPaint(size: const Size(200, 200), painter: _Solids()),
    );

    expect(tester.takeException(), isNull);
  });

  test('a ring is open in the middle', () async {
    final recorder = PictureRecorder();
    SolidCanvas(
      Canvas(recorder),
      _camera,
    ).solid(Mesh.ring(2, .4), Pose.none, Stuff(const Color(0xFF808080)));
    final image = await recorder.endRecording().toImage(200, 200);
    final data = (await image.toByteData())!;
    image.dispose();
    int alpha(int x, int y) => data.getUint8((y * 200 + x) * 4 + 3);

    expect(alpha(100, 100), 0);
    expect([
      for (final x in [62, 138]) alpha(x, 100),
    ], everyElement(255));
  });

  test('the shadow of a point is that of the light of the app', () {
    const point = Vec(1, 2, 0);

    expect(
      SolidCanvas(Canvas(PictureRecorder()), _camera).fallen(point, -1),
      _camera.fallen(point, -1, Light.sun),
    );
  });

  test('text keeps its size wherever the drawing lies', () {
    final text = TextPainter(
      text: const TextSpan(text: '20'),
      textDirection: TextDirection.ltr,
    )..layout();
    addTearDown(text.dispose);
    Set<Letters> at(double down) => lettersIn(
      (canvas) => SolidCanvas(canvas, _camera).flatAround(
        Pose.turnY(.5),
        Offset.zero,
        (canvas) => text.paint(canvas, Offset.zero),
      ),
      down: down,
    );

    expect(at(900), at(0));
    // 200 wide at a distance of about 10.
    expect(at(0).single.size, closeTo(200 * 20, 200));
  });
}
