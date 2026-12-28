import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/solid/light.dart';
import 'package:zenith/ui/solid/mesh.dart';
import 'package:zenith/ui/solid/solid_model.dart';
import 'package:zenith/ui/solid/space.dart';

const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);

final _camera = Camera(
  eye: const Vec(0, 0, 10),
  target: const Vec(0, 0, 0),
  focus: 100,
  middle: const Offset(20, 20),
);

SolidPart _cube(Color colour, {double z = 0, double nearer = 0}) => SolidPart(
  Mesh.block(2, 2, 1),
  Pose.move(0, 0, z),
  Stuff(colour),
  nearer: nearer,
);

/// Whether the middle of the picture is more red than blue.
Future<bool> _redInFront(List<(SolidGroup, Pose)> groups) async {
  final recorder = PictureRecorder();
  drawGroups(Canvas(recorder), _camera, groups);
  final image = await recorder.endRecording().toImage(40, 40);
  final data = (await image.toByteData())!;
  image.dispose();
  final at = (20 * 40 + 20) * 4;
  expect(data.getUint8(at + 3), 255);
  return Uint8List.sublistView(data)[at] > data.getUint8(at + 2);
}

void main() {
  test('the nearer solid covers the other one, in any order', () async {
    final near = SolidGroup([_cube(_red, z: 1.5)]);
    final far = SolidGroup([_cube(_blue, z: -1.5)]);

    expect(await _redInFront([(near, Pose.none), (far, Pose.none)]), isTrue);
    expect(await _redInFront([(far, Pose.none), (near, Pose.none)]), isTrue);
    // The other one is moved in front of it.
    expect(
      await _redInFront([(near, Pose.none), (far, Pose.move(0, 0, 5))]),
      isFalse,
    );
  });

  test('a part that lies on another one is not covered by it', () async {
    Future<bool> red(double nearer) => _redInFront([
      (
        SolidGroup([_cube(_red, nearer: nearer), _cube(_blue, z: .1)]),
        Pose.none,
      ),
    ]);

    expect(await red(0), isFalse);
    expect(await red(.3), isTrue);
  });

  test('each part of a group keeps its place and its colour', () async {
    final group = SolidGroup([
      for (final (x, colour) in [(-1.2, _red), (1.2, _blue)])
        SolidPart(Mesh.block(2, 2, 1), Pose.move(x, 0, 0), Stuff(colour)),
    ]);
    final recorder = PictureRecorder();
    drawGroups(Canvas(recorder), _camera, [(group, Pose.none)]);
    final image = await recorder.endRecording().toImage(40, 40);
    final data = Uint8List.sublistView((await image.toByteData())!);
    image.dispose();
    (int, int, int) at(int x) {
      final place = (20 * 40 + x) * 4;
      return (data[place], data[place + 2], data[place + 3]);
    }

    final (redLeft, blueLeft, _) = at(8);
    final (redRight, blueRight, _) = at(32);
    expect(redLeft, greaterThan(blueLeft));
    expect(blueRight, greaterThan(redRight));
    expect(at(20).$3, 0, reason: 'nothing lies between them');
  });

  test('the shadow is worked out again only once the group moves', () {
    final group = SolidGroup([_cube(_red)]);
    final first = group.shade(_camera, Pose.none, -2);

    expect(group.shade(_camera, Pose.none, -2), same(first));
    final moved = group.shade(_camera, Pose.move(1, 0, 0), -2);
    expect(moved.getBounds().left, greaterThan(first.getBounds().left));
  });

  test('nothing to draw is no error', () {
    drawGroups(Canvas(PictureRecorder()), _camera, []);
  });

  test('a way starts and ends softly', () {
    expect(
      [softly(-1), softly(0), softly(.5), softly(1), softly(2)],
      [0, 0, .5, 1, 1],
    );
    expect(softly(.1), lessThan(.1));
  });
}
