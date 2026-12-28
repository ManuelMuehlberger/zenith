// Finds the text that a frame draws, with the size the engine takes it for. The
// engine keeps a picture of every letter for each size, and hangs for a moment
// when it has to make room for new ones.
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// A piece of text in a frame. Equal pieces need the same pictures of letters.
typedef Letters = ({double wide, double high, int size});

/// The text of everything in the window. The place does not count.
Set<Letters> lettersOf(WidgetTester tester) {
  final canvas = LetterCanvas();
  _LetterContext(
    canvas,
  ).paintChild(tester.binding.renderViews.first.child!, Offset.zero);
  return canvas.letters;
}

/// The text of what [paint] draws, on a canvas [down] below the top.
Set<Letters> lettersIn(void Function(Canvas canvas) paint, {double down = 0}) {
  final canvas = LetterCanvas()..translate(0, down);
  paint(canvas);
  return canvas.letters;
}

/// Draws nothing, and notes the text.
class LetterCanvas implements Canvas {
  final letters = <Letters>{};
  final _kept = <Matrix4>[];
  var _now = Matrix4.identity();

  @override
  void save() => _kept.add(_now.clone());

  @override
  void saveLayer(Rect? bounds, Paint paint) => save();

  @override
  void restore() => _now = _kept.removeLast();

  @override
  int getSaveCount() => _kept.length + 1;

  @override
  void restoreToCount(int count) {
    while (getSaveCount() > count) {
      restore();
    }
  }

  @override
  void translate(double dx, double dy) => _now.translateByDouble(dx, dy, 0, 1);

  @override
  void scale(double sx, [double? sy]) => _now.scaleByDouble(sx, sy ?? sx, 1, 1);

  @override
  void rotate(double radians) => _now.rotateZ(radians);

  @override
  void transform(Float64List matrix4) =>
      _now.multiply(Matrix4.fromFloat64List(matrix4));

  /// As in the engine: from the transform alone, in steps of 1/200, without
  /// what gets smaller in the depth.
  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) {
    final m = _now.storage;
    final size = max(
      sqrt(m[0] * m[0] + m[1] * m[1]),
      sqrt(m[4] * m[4] + m[5] * m[5]),
    );
    letters.add((
      wide: paragraph.longestLine,
      high: paragraph.height,
      size: (size * 200).round(),
    ));
  }

  @override
  Object? noSuchMethod(Invocation invocation) => null;
}

/// Paints every layer into one [LetterCanvas].
class _LetterContext extends PaintingContext {
  _LetterContext(this._letters) : super(ContainerLayer(), Rect.largest);
  final LetterCanvas _letters;

  @override
  Canvas get canvas => _letters;

  @override
  void paintChild(RenderObject child, Offset offset) =>
      child.paint(this, offset);

  @override
  void stopRecordingIfNeeded() {}

  @override
  void addLayer(Layer layer) {}

  @override
  void pushLayer(
    ContainerLayer childLayer,
    PaintingContextCallback painter,
    Offset offset, {
    Rect? childPaintBounds,
  }) => painter(this, offset);

  @override
  TransformLayer? pushTransform(
    bool needsCompositing,
    Offset offset,
    Matrix4 transform,
    PaintingContextCallback painter, {
    TransformLayer? oldLayer,
  }) {
    _letters
      ..save()
      ..translate(offset.dx, offset.dy)
      ..transform(transform.storage)
      ..translate(-offset.dx, -offset.dy);
    painter(this, offset);
    _letters.restore();
    return null;
  }

  @override
  ClipRectLayer? pushClipRect(
    bool needsCompositing,
    Offset offset,
    Rect clipRect,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.hardEdge,
    ClipRectLayer? oldLayer,
  }) {
    painter(this, offset);
    return null;
  }

  @override
  ClipRRectLayer? pushClipRRect(
    bool needsCompositing,
    Offset offset,
    Rect bounds,
    RRect clipRRect,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.antiAlias,
    ClipRRectLayer? oldLayer,
  }) {
    painter(this, offset);
    return null;
  }

  @override
  ClipPathLayer? pushClipPath(
    bool needsCompositing,
    Offset offset,
    Rect bounds,
    Path clipPath,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.antiAlias,
    ClipPathLayer? oldLayer,
  }) {
    painter(this, offset);
    return null;
  }

  @override
  OpacityLayer pushOpacity(
    Offset offset,
    int alpha,
    PaintingContextCallback painter, {
    OpacityLayer? oldLayer,
  }) {
    painter(this, offset);
    return OpacityLayer(alpha: alpha);
  }
}
