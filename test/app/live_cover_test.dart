import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/app/live_cover.dart';
import 'package:zenith/domain/cover.dart';

import '../helpers/cover_picture.dart';

CoverSpec _spec({String? image, bool ghost = false}) => CoverSpec(
  style: CoverStyle.rings,
  color: CoverColor.steel,
  image: image,
  exercises: [
    if (!ghost)
      const CoverExercise(family: CoverFamily.chest, sets: 3, firstReps: 8),
  ],
);

/// The colours of a picture, and its side in pixels.
Future<(int side, Set<int> colors)> _look(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  final bytes = (await image.toByteData())!;
  expect(image.width, image.height);
  return (
    image.width,
    {
      for (var at = 0; at < bytes.lengthInBytes; at += 4)
        bytes.getUint32(at) >> 8,
    },
  );
}

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  Future<void> drawn(
    WidgetTester tester,
    CoverSpec spec,
    String? folder,
    Future<void> Function(Uint8List png) check,
  ) => tester.runAsync(() async => check((await drawLiveCover(spec, folder))!));

  testWidgets('has the size the phone takes', (tester) async {
    for (final (platform, side) in [
      (TargetPlatform.android, 216),
      (TargetPlatform.iOS, 144),
    ]) {
      debugDefaultTargetPlatformOverride = platform;
      await drawn(tester, _spec(), null, (png) async {
        final (width, colors) = await _look(png);
        expect(width, side);
        expect(colors.length, greaterThan(2));
      });
    }
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('shows an own picture, else the drawn style', (tester) async {
    final folder = Directory.systemTemp.createTempSync('live_cover');
    addTearDown(() => folder.deleteSync(recursive: true));
    writeCoverPicture('${folder.path}/own.bmp');
    const sun = 0xFFD65A;

    await drawn(tester, _spec(image: 'own.bmp'), folder.path, (png) async {
      expect((await _look(png)).$2, contains(sun));
    });
    await drawn(tester, _spec(image: 'gone.bmp'), folder.path, (png) async {
      final (_, colors) = await _look(png);
      expect(colors, isNot(contains(sun)));
      expect(colors.length, greaterThan(2));
    });
  });

  testWidgets('of an empty workout is the ghost', (tester) async {
    late Uint8List ghost;
    await drawn(tester, _spec(ghost: true), null, (png) async => ghost = png);
    await drawn(tester, _spec(), null, (png) async {
      expect(png, isNot(ghost));
    });
  });

  testWidgets('every style has all of its exercises', (tester) async {
    CoverSpec of(CoverStyle style, int exercises) => CoverSpec(
      style: style,
      color: CoverColor.steel,
      exercises: [
        for (final family in CoverFamily.values.take(exercises))
          CoverExercise(family: family, sets: 3, firstReps: 8),
      ],
    );
    final pictures = <String>{};
    for (final style in CoverStyle.values) {
      for (final exercises in [2, 3]) {
        await drawn(tester, of(style, exercises), null, (png) async {
          pictures.add(png.join(','));
        });
      }
    }
    expect(pictures, hasLength(CoverStyle.values.length * 2));
  });
}
