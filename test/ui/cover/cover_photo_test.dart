import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/cover.dart';

import '../../helpers/cover_picture.dart';
import '../../helpers/redesign_checks.dart';

const _blue = Color(0xFF5A96DC);
const _green = Color(0xFF267850);

const _spec = CoverSpec(
  style: CoverStyle.rings,
  color: CoverColor.night,
  exercises: [CoverExercise(family: CoverFamily.chest, sets: 4, firstReps: 8)],
  image: 'cover_a.bmp',
);

void main() {
  late Directory folder;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('zenith_cover');
    writeCoverPicture('${folder.path}/cover_a.bmp');
  });
  tearDown(() {
    folder.deleteSync(recursive: true);
    imageCache.clear();
  });

  Widget boundary(Widget cover) => RepaintBoundary(
    key: const Key('picture'),
    child: CoverFolder(folderOf: () => folder.path, child: cover),
  );

  /// Files are read outside the clock of the test.
  Future<void> loaded(WidgetTester tester) async {
    for (var round = 0; round < 5; round++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
  }

  /// The colour of what is shown, [x] and [y] from 0 to 1.
  Future<Color> colorAt(WidgetTester tester, double x, double y) async {
    final render = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('picture')),
    );
    late Color color;
    await tester.runAsync(() async {
      final image = await render.toImage();
      final data = await image.toByteData();
      final at =
          4 *
          ((y * (image.height - 1)).round() * image.width +
              (x * (image.width - 1)).round());
      color = Color.fromARGB(
        data!.getUint8(at + 3),
        data.getUint8(at),
        data.getUint8(at + 1),
        data.getUint8(at + 2),
      );
      image.dispose();
    });
    return color;
  }

  void expectNear(Color actual, Color expected) {
    expect(actual.r, closeTo(expected.r, 0.04));
    expect(actual.g, closeTo(expected.g, 0.04));
    expect(actual.b, closeTo(expected.b, 0.04));
  }

  testWidgets('shows the middle of the own picture', (tester) async {
    await pumpZ(tester, boundary(const WorkoutCover(_spec, size: 100)));
    await loaded(tester);

    expectNear(await colorAt(tester, 0.2, 0.2), _blue);
    expectNear(await colorAt(tester, 0.2, 0.9), _green);
  });

  testWidgets('is uncovered from the bottom, set by set', (tester) async {
    await pumpZ(
      tester,
      boundary(const WorkoutCover(_spec, size: 100, visibleSets: 1)),
    );
    await loaded(tester);

    expectNear(await colorAt(tester, 0.2, 0.9), _green);
    final ground = CoverPalette.looks[CoverColor.night.index].background;
    expectNear(
      await colorAt(tester, 0.2, 0.2),
      Color.alphaBlend(_blue.withValues(alpha: 0.25), ground),
    );
  });

  testWidgets('draws the style for a file that is missing or broken', (
    tester,
  ) async {
    Future<Color> center(String? image) async {
      await pumpZ(
        tester,
        boundary(
          WorkoutCover(
            CoverSpec(
              style: _spec.style,
              color: _spec.color,
              exercises: _spec.exercises,
              image: image,
            ),
            size: 100,
          ),
        ),
      );
      await loaded(tester);
      return colorAt(tester, 0.5, 0.2);
    }

    File('${folder.path}/cover_broken.bmp').writeAsStringSync('no picture');
    final drawn = await center(null);

    expect(await center('cover_gone.bmp'), drawn);
    expect(await center('cover_broken.bmp'), drawn);
  });

  testWidgets('decodes no more than is shown', (tester) async {
    writeCoverPicture('${folder.path}/big.bmp', width: 400, height: 300);

    Future<(int, int)> decoded(int pixels) async {
      late ui.Image image;
      await tester.runAsync(() async {
        final stream = CoverPhoto(
          '${folder.path}/big.bmp',
          pixels: pixels,
        ).resolve(ImageConfiguration.empty);
        final read = stream.completer!;
        final listener = ImageStreamListener((info, _) => image = info.image);
        read.addListener(listener);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      return (image.width, image.height);
    }

    expect(await decoded(30), (40, 30));
    expect(await decoded(1000), (400, 300));

    // Also without a widget.
    await tester.runAsync(() async {
      final codec = await CoverPhoto(
        '${folder.path}/big.bmp',
        pixels: 30,
      ).decode();
      final image = (await codec.getNextFrame()).image;
      expect((image.width, image.height), (40, 30));
    });
  });
}
