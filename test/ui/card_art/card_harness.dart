import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/ui/card_art/card_canvas.dart';

/// A card as wide as its pictures are drawn for.
const cardSize = Size(322, 238);

CoverSpec cover(
  CoverStyle style, {
  CoverColor color = CoverColor.orange,
  List<int> sets = const [4, 3, 3],
  CoverFamily? family,
}) => CoverSpec(
  style: style,
  color: color,
  exercises: [
    for (final (i, count) in sets.indexed)
      CoverExercise(
        family: family ?? CoverFamily.values[i % 6],
        sets: count,
        firstReps: 8,
      ),
  ],
);

/// The calls of [draw] named [name], such as `#drawPath`.
List<Invocation> callsOf(
  void Function(CardCanvas card) draw,
  Symbol name, {
  CoverColor color = CoverColor.orange,
  double swipe = 0,
}) {
  final canvas = TestRecordingCanvas();
  draw(CardCanvas(canvas, cardSize, color, swipe: swipe));
  return [
    for (final call in canvas.invocations)
      if (call.invocation.memberName == name) call.invocation,
  ];
}

/// The colours of the filled and drawn paths of [draw], in their order. As
/// numbers, because a paint keeps them less exactly.
List<int> colorsOf(
  void Function(CardCanvas card) draw, {
  CoverColor color = CoverColor.orange,
}) => [
  for (final call in callsOf(draw, #drawPath, color: color))
    (call.positionalArguments[1] as Paint).color.toARGB32(),
];

/// The pixels of [draw], to tell two pictures apart.
Future<List<int>> pixelsOf(
  WidgetTester tester,
  void Function(CardCanvas card) draw, {
  CoverColor color = CoverColor.orange,
  double swipe = 0,
}) async {
  final recorder = ui.PictureRecorder();
  draw(CardCanvas(Canvas(recorder), cardSize, color, swipe: swipe));
  final picture = recorder.endRecording();
  return (await tester.runAsync(() async {
    final image = await picture.toImage(322, 238);
    final bytes = await image.toByteData();
    image.dispose();
    return bytes!.buffer.asUint8List();
  }))!;
}

/// The alpha at [x], [y].
int alphaAt(List<int> pixels, int x, int y) => pixels[(y * 322 + x) * 4 + 3];
