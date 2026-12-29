import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/lifted/lifted_picture.dart';
import 'lifted_scene.dart';

// The words of the card. They are drawn, so that a circle can run through them.

const _titleTop = 14.0;

TextPainter _text(
  String text,
  TextStyle style,
  Color color,
  TextScaler scaler, {
  double most = double.infinity,
}) => TextPainter(
  text: TextSpan(
    text: text,
    style: style.copyWith(color: color),
  ),
  textDirection: TextDirection.ltr,
  textScaler: scaler,
  maxLines: 1,
  ellipsis: '…',
)..layout(maxWidth: most);

/// The title, the unit, the number without water behind it and the line below.
void paintHead(Canvas canvas, LiftedScene scene, Color color) {
  const inset = ZSize.cardPadding;
  final unit = _text(scene.unit.name, ZText.label, color, scene.scaler);
  final room = scene.width - inset * 2;
  final title = _text(
    scene.title,
    ZText.label,
    color,
    scene.scaler,
    most: room - unit.width - 10,
  );
  final line = _text(scene.line, ZText.label, color, scene.scaler, most: room);
  title.paint(canvas, const Offset(inset, _titleTop));
  unit.paint(canvas, Offset(scene.width - inset - unit.width, _titleTop));
  line.paint(
    canvas,
    // Without the sides of the letters there is less between the two.
    Offset(inset, scene.lineTop - (scene.day ? 32 : 0)),
  );
  for (final painter in [title, unit, line]) {
    painter.dispose();
  }
  if (!scene.day) return;
  paintFlatNumber(
    canvas,
    scene.number,
    color,
    width: scene.width,
    top: scene.top,
  );
}

const _short = ['Legs', 'Back', 'Chest', 'Arms'];
const _square = 11.0;
const _afterSquare = 7.0;

/// The names of the rows below the wall, each with the square of its colour.
/// Where they do not fit side by side they get smaller together.
List<({MountainLayer layer, Rect place, TextScaler scaler})> legendOf(
  LiftedScene scene,
) {
  final room = scene.width - 32;
  List<double> widths(TextScaler scaler) => [
    for (final name in _short)
      () {
        final painter = _text(name, ZText.small, LiftedPalette.words, scaler);
        final width = painter.width;
        painter.dispose();
        return width + _square + _afterSquare;
      }(),
  ];
  var scaler = scene.scaler;
  var own = widths(scaler);
  var all = own.fold(0.0, (a, b) => a + b);
  if (all > room - 30) {
    // The squares keep their size.
    final squares = own.length * (_square + _afterSquare);
    scaler = TextScaler.linear(
      scaler.scale(1) * (room - 30 - squares) / (all - squares),
    );
    own = widths(scaler);
    all = own.fold(0.0, (a, b) => a + b);
  }
  final gap = (room - all) / (own.length - 1);
  var left = 16.0;
  return [
    for (final (i, width) in own.indexed)
      () {
        final from = left;
        left += width + gap;
        return (
          layer: MountainLayer.values[i],
          place: Rect.fromLTRB(from, scene.foot, from + width, scene.height),
          scaler: scaler,
        );
      }(),
  ];
}

void paintLegend(Canvas canvas, LiftedScene scene) {
  final pick = scene.pick;
  for (final (:layer, :place, :scaler) in legendOf(scene)) {
    final on = pick is RowPick && pick.layer == layer;
    final painter = _text(
      _short[layer.index],
      on ? ZText.smallStrong : ZText.small,
      on ? LiftedPalette.words : LiftedPalette.softWords,
      scaler,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        place.left,
        place.center.dy - _square / 2,
        _square,
        _square,
      ),
      Paint()..color = LiftedPalette.blocks[layer.index].first,
    );
    painter
      ..paint(
        canvas,
        Offset(
          place.left + _square + _afterSquare,
          place.center.dy - painter.height / 2,
        ),
      )
      ..dispose();
  }
}

/// Months below the hill, or years where there are many. Later names win over
/// earlier ones that would touch them.
void paintPeriods(Canvas canvas, LiftedScene scene, {double clear = 1}) {
  final periods = scene.report.periods;
  final years = periods.length > 7;
  final pick = scene.pick;
  var free = scene.width - 10;
  for (var i = periods.length - 1; i >= 0; i--) {
    final from = periods[i].period.from;
    if (years && i > 0 && periods[i - 1].period.from.year == from.year) {
      continue;
    }
    final on = pick is PeriodPick && pick.index == i;
    final painter = _text(
      years ? '${from.year}' : monthName(from).substring(0, 3),
      ZText.small,
      (on ? LiftedPalette.words : LiftedPalette.softWords).withValues(
        alpha: clear,
      ),
      scene.scaler,
    );
    final (left, right) = scene.hill!.span(i);
    final wide = painter.width;
    final at = years
        ? max(12.0, left)
        : max(10.0, min((left + right - wide) / 2, scene.width - 12 - wide));
    if (at + wide <= free) {
      painter.paint(
        canvas,
        Offset(at, (scene.foot + scene.height - painter.height) / 2),
      );
      free = at - 8;
    }
    painter.dispose();
  }
}

/// The name of each layer at its right end, leaning with the slope. One that
/// does not fit is cut to its first word or left out.
void paintLayerNames(Canvas canvas, LiftedScene scene, {double clear = 1}) {
  if (clear <= 0) return;
  for (final layer in MountainLayer.values) {
    for (final text in {layer.label, _short[layer.index]}) {
      final painter = _text(
        text,
        ZText.smallStrong,
        SunPalette.names[layer.index].withValues(alpha: clear),
        scene.scaler,
      );
      final drawn = _nameOn(canvas, scene, layer.index, painter);
      painter.dispose();
      if (drawn) break;
    }
  }
}

bool _nameOn(Canvas canvas, LiftedScene scene, int layer, TextPainter name) {
  final hill = scene.hill!;
  final right = scene.width - 14;
  final left = right - name.width;
  double middle(double x) =>
      (hill.edgeAt(layer, x) + hill.edgeAt(layer - 1, x)) / 2;
  final (a, b) = (middle(left), middle(right));
  const samples = 8;
  final half = name.height * 0.42;
  for (var i = 0; i <= samples; i++) {
    final x = left + name.width * i / samples;
    final y = a + (b - a) * i / samples;
    if (y - half < hill.edgeAt(layer, x) ||
        y + half > hill.edgeAt(layer - 1, x)) {
      return false;
    }
  }
  canvas
    ..save()
    ..translate(right, b)
    ..rotate(atan2(b - a, name.width));
  name.paint(canvas, Offset(-name.width, -name.height / 2));
  canvas.restore();
  return true;
}
