import 'dart:async';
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

  bool near(Color a, Color b) =>
      (a.r - b.r).abs() < 0.04 &&
      (a.g - b.g).abs() < 0.04 &&
      (a.b - b.b).abs() < 0.04;

  /// Files are read outside the clock of the test, which takes a while on a
  /// busy computer. Waits for the colour, ten seconds at most.
  Future<void> expectColorAt(
    WidgetTester tester,
    double x,
    double y,
    Color expected,
  ) async {
    var color = await colorAt(tester, x, y);
    for (var round = 0; round < 500 && !near(color, expected); round++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      color = await colorAt(tester, x, y);
    }
    expect(near(color, expected), isTrue, reason: '$color, not $expected');
  }

  testWidgets('shows the middle of the own picture', (tester) async {
    await pumpZ(tester, boundary(const WorkoutCover(_spec, size: 100)));

    await expectColorAt(tester, 0.2, 0.2, _blue);
    await expectColorAt(tester, 0.2, 0.9, _green);
  });

  testWidgets('is uncovered from the bottom, set by set', (tester) async {
    await pumpZ(
      tester,
      boundary(const WorkoutCover(_spec, size: 100, visibleSets: 1)),
    );

    await expectColorAt(tester, 0.2, 0.9, _green);
    final ground = CoverTones.light.looks[CoverColor.night.index].background;
    await expectColorAt(
      tester,
      0.2,
      0.2,
      Color.alphaBlend(_blue.withValues(alpha: 0.25), ground),
    );
  });

  testWidgets('draws the style for a file that is missing or broken', (
    tester,
  ) async {
    Future<void> show(String? image) async {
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
    }

    File('${folder.path}/cover_broken.bmp').writeAsStringSync('no picture');
    await show(null);
    final drawn = await colorAt(tester, 0.5, 0.2);

    for (final image in ['cover_gone.bmp', 'cover_broken.bmp']) {
      await show(image);
      // Nothing is drawn while the file is read.
      expect(near(await colorAt(tester, 0.5, 0.2), drawn), isFalse);
      await expectColorAt(tester, 0.5, 0.2, drawn);
    }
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
        final read = Completer<ui.Image>();
        stream.addListener(
          ImageStreamListener((info, _) => read.complete(info.image)),
        );
        image = await read.future;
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
