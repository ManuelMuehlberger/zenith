import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import 'lifted_field.dart';

// The card "Weight lifted" as one picture: the ripples and the number in block
// letters.

/// Where the number stands: its left edge and baseline.
const _left = 16.0;
const _baseline = 118.0;

/// How deep the letters are, and how far a step down moves to the right.
const _deep = 36.0;
const _slant = 0.8;

/// What the picture shows. [height] is that of the card, [top] the room above
/// the picture for a title that grew. The [tones] belong to it, or it would keep
/// those of the other appearance.
typedef LiftedPicture = ({
  String text,
  List<double> parts,
  double width,
  double height,
  double top,
  double ratio,
  LiftedTones tones,
});

/// The size of the letters as a share of the largest one: smaller for longer
/// numbers, and so that they fit any width.
double _scaleFor(String text, double textWidth, double cardWidth) {
  final size = text.length > 6
      ? 72
      : text.length > 5
      ? 82
      : 92;
  final room = cardWidth - _left - _deep * _slant - 8;
  return min(size / 92, room / textWidth);
}

/// The sides of [count] layers, the oldest first.
List<Color> sideTones(int count) {
  const ramp = LiftedPalette.sides;
  const few = LiftedPalette.fewSides;
  if (count == 1) return [few.last];
  if (count < 5) return few.sublist(few.length - count);
  if (count <= ramp.length) return ramp.sublist(ramp.length - count);
  return [
    for (var i = 0; i < count; i++)
      () {
        final at = i * (ramp.length - 1) / (count - 1);
        final low = at.floor().clamp(0, ramp.length - 2);
        return Color.lerp(ramp[low], ramp[low + 1], at - low)!;
      }(),
  ];
}

TextPainter _number(String text, Color color) => TextPainter(
  text: TextSpan(
    text: text,
    style: ZText.lifted.copyWith(color: color),
  ),
  textDirection: TextDirection.ltr,
)..layout();

/// The ink of the letters and their sides, close enough for soft water.
List<LetterInk> _inkOf(
  TextPainter number,
  String text,
  double scale,
  double top,
) {
  final size = ZText.lifted.fontSize! * scale;
  final baseline = top + _baseline;
  return [
    for (var i = 0; i < text.length; i++)
      for (final box in number.getBoxesForSelection(
        TextSelection(baseOffset: i, extentOffset: i + 1),
      ))
        for (var deep = 0.0; deep <= _deep; deep += 6)
          (
            left: _left + box.left * scale + deep * _slant + size * 0.03,
            right: _left + box.right * scale + deep * _slant - size * 0.01,
            top: baseline + deep - size * (text[i] == ',' ? 0.18 : 0.73),
            bottom: baseline + deep + size * (text[i] == ',' ? 0.16 : 0),
          ),
  ];
}

Path _ringsOf(LetterField field, List<Drop> drops) {
  // Even and odd, so that rings of two drops cut each other out.
  final path = Path()..fillType = PathFillType.evenOdd;
  for (final drop in drops) {
    for (final radius in ringRadii(drop.radius)) {
      _addLoop(path, ringLoop(field, drop, radius));
    }
  }
  return path;
}

void _addLoop(Path path, List<double>? loop) {
  if (loop == null) return;
  path.addPolygon([
    for (var i = 0; i < loop.length; i += 2) Offset(loop[i], loop[i + 1]),
  ], true);
}

/// The ripples in two tones, the newest one reddish.
void _paintWater(
  Canvas canvas,
  Path rings,
  Path? newest,
  Color water,
  Color tone,
  Color newestTone,
) {
  canvas.drawPath(rings, Paint()..color = tone);
  if (newest == null) return;
  canvas
    ..save()
    ..clipPath(newest)
    ..drawColor(water, BlendMode.srcOver)
    ..drawPath(rings, Paint()..color = newestTone)
    ..restore();
}

/// The brighter water beside the letters.
void _paintLight(
  Canvas canvas,
  Rect card,
  Path rings,
  Path? newest,
  Color water,
  List<LetterInk> ink,
) {
  canvas.saveLayer(card, Paint());
  _paintWater(
    canvas,
    rings,
    newest,
    water,
    LiftedPalette.rippleLit,
    LiftedPalette.newestLit,
  );
  canvas.saveLayer(card, Paint()..blendMode = BlendMode.dstIn);
  final soft = Paint()
    ..color = LiftedPalette.mask
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11);
  final shape = Path();
  for (final box in ink) {
    shape.addRect(
      Rect.fromLTRB(box.left, box.top, box.right, box.bottom).inflate(7),
    );
  }
  canvas
    ..drawPath(shape, soft)
    ..restore()
    ..restore();
}

/// One layer of the sides for each part, the newest right behind the face.
void _paintNumber(
  Canvas canvas,
  LiftedPicture picture,
  TextPainter face,
  double scale,
) {
  final parts = picture.parts;
  final sum = parts.fold<double>(0, (a, b) => a + b);
  final tones = sideTones(parts.length);
  final sides = [for (final tone in tones) _number(picture.text, tone)];
  final ascent = face.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  final baseline = picture.top + _baseline;
  void write(TextPainter painter, double deep) {
    canvas
      ..save()
      ..translate(_left + deep * _slant, baseline + deep)
      ..scale(scale);
    painter.paint(canvas, Offset(0, -ascent));
    canvas.restore();
  }

  // Where each layer ends, from the face down.
  final ends = <double>[];
  var end = 0.0;
  for (final kg in parts.reversed) {
    ends.add(end += kg / sum * _deep);
  }
  for (var deep = _deep; deep >= 0.5; deep -= 0.5) {
    final below = ends.indexWhere((to) => deep <= to + 0.001);
    final layer = below < 0 ? parts.length - 1 : below;
    write(sides[parts.length - 1 - layer], deep);
  }
  write(face, 0);
  for (final painter in sides) {
    painter.dispose();
  }
}

/// The number without its sides, where [drawLiftedPicture] has it.
void paintFlatNumber(
  Canvas canvas,
  String text,
  Color color, {
  required double width,
  required double top,
}) {
  final painter = _number(text, color);
  final ascent = painter.computeDistanceToActualBaseline(
    TextBaseline.alphabetic,
  );
  canvas
    ..save()
    ..translate(_left, top + _baseline)
    ..scale(_scaleFor(text, painter.width, width));
  painter.paint(canvas, Offset(0, -ascent));
  canvas.restore();
  painter.dispose();
}

/// Draws the whole picture once, to be shown as it is from then on. The ripples
/// give way to what stands [around] the number too, and [drops] take the place
/// of one for each part.
ui.Image drawLiftedPicture(
  LiftedPicture picture, {
  List<LetterInk> around = const [],
  List<Drop>? drops,
}) {
  final face = _number(picture.text, LiftedPalette.face);
  final scale = _scaleFor(picture.text, face.width, picture.width);
  final ink = _inkOf(face, picture.text, scale, picture.top);
  final field = LetterField([...ink, ...around], picture.width, picture.height);
  final fallen =
      drops ??
      liftedDrops(
        picture.parts,
        width: picture.width,
        height: picture.height - picture.top,
        top: picture.top,
      );
  final rings = _ringsOf(field, fallen);
  Path? newest;
  if (fallen.isNotEmpty) {
    newest = Path();
    _addLoop(newest, ringLoop(field, fallen.last, fallen.last.radius));
  }

  final LiftedTones(:water, :ripple) = picture.tones;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(picture.ratio);
  final card = Offset.zero & Size(picture.width, picture.height);
  canvas
    ..clipRect(card)
    ..drawColor(water, BlendMode.srcOver);
  _paintWater(canvas, rings, newest, water, ripple, LiftedPalette.newest);
  _paintLight(canvas, card, rings, newest, water, ink);
  _paintNumber(canvas, picture, face, scale);
  face.dispose();

  final drawn = recorder.endRecording();
  final image = drawn.toImageSync(
    (picture.width * picture.ratio).ceil(),
    (picture.height * picture.ratio).ceil(),
  );
  drawn.dispose();
  return image;
}
