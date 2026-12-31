import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/cover/cover_painting.dart';

import '../../helpers/dark.dart';
import '../../helpers/oval.dart';

CoverSpec _spec(CoverStyle style, {int sets = 3, int reps = 8}) => CoverSpec(
  style: style,
  color: CoverColor.orange,
  exercises: [
    CoverExercise(family: CoverFamily.legs, sets: sets, firstReps: reps),
  ],
);

Future<Color> _pixel(WidgetTester tester, ui.Image image, int x, int y) async {
  final data = (await tester.runAsync(image.toByteData))!;
  final i = (y * image.width + x) * 4;
  return Color.fromARGB(
    data.getUint8(i + 3),
    data.getUint8(i),
    data.getUint8(i + 1),
    data.getUint8(i + 2),
  );
}

void main() {
  test('reads lines, curves and both kinds of arc', () {
    final path = parseCoverPath(
      'M0 0 H10 V10 L0 10 C0 8 0 2 0 0 Z M20 20 a5 5 0 1 0 10 0 '
      'A5 5 0 1 0 20 20 Z',
    );

    expect(path.getBounds(), const Rect.fromLTRB(0, 0, 30, 25));
    expect(() => parseCoverPath('Q1 1 2 2'), throwsFormatException);
  });

  test('applies a transform list from the right', () {
    final matrix = parseCoverTransform(
      'translate(10 20) scale(0.5 0.5) rotate(90 50 50)',
    );

    final point = MatrixUtils.transformPoint(matrix, Offset.zero);

    expect(point.dx, closeTo(60, 0.001));
    expect(point.dy, closeTo(20, 0.001));
  });

  test('computes the geometry of the same input once', () {
    final first = PreparedCover.of(_spec(CoverStyle.bloom));

    expect(PreparedCover.of(_spec(CoverStyle.bloom)), same(first));
    expect(
      PreparedCover.of(_spec(CoverStyle.bloom, sets: 4)),
      isNot(same(first)),
    );
  });

  testWidgets('keeps one image for each size and disposes the oldest', (
    tester,
  ) async {
    final images = CoverImages(maxBytes: 2 * 100 * 100 * 4);
    final cover = PreparedCover.of(_spec(CoverStyle.mosaic));
    ui.Image of(int pixels) =>
        images.of(cover, pixels: pixels, corner: 24, steps: 3);

    final first = of(100);
    expect(of(100), same(first));
    expect(images.length, 1);

    final second = of(99);
    of(100);
    of(98);

    expect(second.debugDisposed, isTrue);
    expect(first.debugDisposed, isFalse);
    expect(images.length, 2);
    expect(images.bytes, (100 * 100 + 98 * 98) * 4);

    images.clear();
    expect(first.debugDisposed, isTrue);
    expect(images.bytes, 0);
  });

  testWidgets('tiles meet without a gap, corners are cut, the ghost is faint', (
    tester,
  ) async {
    final images = CoverImages();
    // 13 sets of legs: four lines with tiles of a third and a quarter.
    final cover = PreparedCover.of(_spec(CoverStyle.mosaic, sets: 13));
    final image = images.of(cover, pixels: 301, corner: 60, steps: 13);
    final data = (await tester.runAsync(image.toByteData))!;

    for (var x = 61; x < 240; x++) {
      expect(data.getUint8((150 * image.width + x) * 4 + 3), 255);
    }
    expect((await _pixel(tester, image, 1, 1)).a, 0);

    // The ground of the ghost stays, only the shapes on it are faint.
    final ghost = images.of(
      PreparedCover.of(
        const CoverSpec(style: CoverStyle.mosaic, color: CoverColor.orange),
      ),
      pixels: 100,
      corner: 24,
      steps: 13,
    );
    final ground = CoverPalette.covers[CoverColor.orange.index].first;
    final shape = CoverPalette.tiles[CoverColor.orange.index].first.$2;
    final faint = await _pixel(tester, ghost, 12, 8);
    expect(faint.a, 1);
    expect(
      faint.r,
      closeTo(
        ground.r + (shape.r - ground.r) * CoverPalette.ghostOpacity,
        0.02,
      ),
    );
    images.clear();
  });

  testWidgets('a ring of one set is visible all around', (tester) async {
    final images = CoverImages();
    final cover = PreparedCover.of(_spec(CoverStyle.rings, sets: 1));
    final image = images.of(cover, pixels: 100, corner: 24, steps: 1);

    for (final (x, y) in [(50, 19), (50, 81), (19, 50), (81, 50)]) {
      expect(await _pixel(tester, image, x, y), const Color(0xFFFF5330));
    }
    images.clear();
  });

  test('a ring of one set is no circle of its own to the engine', () {
    final canvas = TestRecordingCanvas();
    PreparedCover.of(_spec(CoverStyle.rings, sets: 1)).paint(canvas);
    final path =
        canvas.invocations.single.invocation.positionalArguments.first as Path;

    expect(drawnAsOval(path), isFalse);
  });

  testWidgets('a tinted shape is painted between its two colours', (
    tester,
  ) async {
    final cover = PreparedCover.of(_spec(CoverStyle.horizon));
    Future<Color> sun(double tint) async {
      final recorder = ui.PictureRecorder();
      cover.paintRun(
        Canvas(recorder),
        cover.runs.first,
        tints: const {0: Color(0xFF00FF00)},
        tint: tint,
      );
      final image = recorder.endRecording().toImageSync(100, 100);
      return _pixel(tester, image, 26 + 3 * 7 % 48, 20);
    }

    expect(await sun(1), const Color(0xFF00FF00));
    expect(await sun(0), isNot(const Color(0xFF00FF00)));
  });

  test('the edge has a shadow and a hairline only where asked for', () {
    const shadow = BoxShadow(color: Color(0x80000000), blurRadius: 8);
    const ring = Color(0x2EFFFFFF);
    void Function(Canvas) edge({BoxShadow? shadow, Color? ring}) =>
        (canvas) => paintCoverEdge(
          canvas,
          const Rect.fromLTWH(0, 0, 96, 96),
          24,
          shadow: shadow,
          ring: ring,
        );

    expect(edge(), paintsNothing);
    expect(edge(shadow: shadow), paintsColour(shadow.color));
    expect(edge(shadow: shadow), isNot(paintsColour(ring)));
    expect(edge(ring: ring), paintsColour(ring));
  });
}
