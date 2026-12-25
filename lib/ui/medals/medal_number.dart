import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';

/// The side of the field in pixels. medal.glsl counts on [_reach] of it.
const medalFieldSide = 512;

const _side = medalFieldSide;

/// The distance in pixels at which the field stops telling distances apart.
const _reach = 96.0;
const _far = 1e12;
const _fontSize = 300.0;
const _widest = 428.0;

/// How far below the middle digits stand, so that their height is centred.
const _baseline = .343;

/// Enough for a page of medals. Each field takes 1 MB.
const _kept = 24;

final _fields = <String, ui.Image>{};
final _pending = <String, Future<ui.Image>>{};

/// [text] as a picture of distances: grey at its outline, brighter inside.
// policy: allow-public-api part of the medal component.
Future<ui.Image> medalNumberField(String text) {
  final made = _fields.remove(text);
  if (made == null) return _pending[text] ??= _make(text);
  // A new future each time, so that it belongs to who asks.
  return Future.value(_fields[text] = made);
}

Future<ui.Image> _make(String text) async {
  try {
    final field = await _field(text);
    if (_fields.length >= _kept) _fields.remove(_fields.keys.first);
    return _fields[text] = field;
  } finally {
    // A field that failed is made again the next time.
    unawaited(_pending.remove(text));
  }
}

/// Forgets every field, so that one test does not wait for another.
@visibleForTesting
void forgetMedalNumbers() {
  _fields.clear();
  _pending.clear();
}

Future<ui.Image> _field(String text) async {
  final letters = await _letters(text);
  final pixels = await compute(distanceField, letters);
  final buffer = await ui.ImmutableBuffer.fromUint8List(pixels);
  final descriptor = ui.ImageDescriptor.raw(
    buffer,
    width: _side,
    height: _side,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  final codec = await descriptor.instantiateCodec();
  final frame = await codec.getNextFrame();
  codec.dispose();
  descriptor.dispose();
  buffer.dispose();
  return frame.image;
}

/// The text in white on black, as RGBA bytes.
Future<Uint8List> _letters(String text) async {
  TextPainter laidOut(double size) => TextPainter(
    text: TextSpan(
      text: text,
      style: ZText.number.copyWith(
        fontSize: size,
        letterSpacing: 0,
        color: MedalPalette.paper,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  var size = _fontSize;
  var painter = laidOut(size);
  if (painter.width > _widest) {
    size *= _widest / painter.width;
    painter.dispose();
    painter = laidOut(size);
  }
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..drawColor(MedalPalette.ink, BlendMode.src);
  final baseline = painter.computeDistanceToActualBaseline(
    TextBaseline.alphabetic,
  );
  painter.paint(
    canvas,
    Offset(
      (_side - painter.width) / 2,
      _side / 2 + _baseline * size - baseline,
    ),
  );
  painter.dispose();
  final picture = recorder.endRecording();
  final image = await picture.toImage(_side, _side);
  final data = await image.toByteData();
  picture.dispose();
  image.dispose();
  return data!.buffer.asUint8List();
}

/// The signed distance to the outline of the bright parts of [rgba], stored as
/// grey, positive inside.
@visibleForTesting
Uint8List distanceField(Uint8List rgba) {
  final toInside = _squaredDistances(rgba, inside: true);
  final toOutside = _squaredDistances(rgba, inside: false);
  var field = Float32List(_side * _side);
  for (var i = 0; i < field.length; i++) {
    final d = math.sqrt(toOutside[i]) - math.sqrt(toInside[i]);
    field[i] = d.clamp(-_reach, _reach);
  }
  // Two soft passes along both directions round off the steps of the pixels.
  for (final step in const [1, _side, 1, _side]) {
    field = _blurred(field, step);
  }
  final pixels = Uint8List(_side * _side * 4);
  for (var i = 0; i < field.length; i++) {
    final grey = (127.5 + field[i] / (2 * _reach) * 255).round().clamp(0, 255);
    pixels.fillRange(i * 4, i * 4 + 3, grey);
    pixels[i * 4 + 3] = 255;
  }
  return pixels;
}

Float32List _blurred(Float32List field, int step) {
  final out = Float32List(field.length);
  final last = field.length - 1;
  for (var i = 0; i <= last; i++) {
    var sum = 0.0;
    for (var k = -3; k <= 3; k++) {
      final at = i + k * step;
      sum += field[at < 0 ? 0 : (at > last ? last : at)];
    }
    out[i] = sum / 7;
  }
  return out;
}

/// For each pixel the squared distance to the nearest one that is [inside].
Float64List _squaredDistances(Uint8List rgba, {required bool inside}) {
  final grid = Float64List(_side * _side);
  for (var i = 0; i < grid.length; i++) {
    grid[i] = (rgba[i * 4] > 127) == inside ? 0 : _far;
  }
  final lines = _Lines();
  for (var x = 0; x < _side; x++) {
    lines.transform(grid, x, _side);
  }
  for (var y = 0; y < _side; y++) {
    lines.transform(grid, y * _side, 1);
  }
  return grid;
}

/// The distance transform of one line, after Felzenszwalb and Huttenlocher:
/// the lower edge of one parabola for each pixel.
class _Lines {
  final _value = Float64List(_side);
  final _at = Int32List(_side);
  final _from = Float64List(_side + 1);

  void transform(Float64List grid, int start, int step) {
    for (var i = 0; i < _side; i++) {
      _value[i] = grid[start + i * step];
    }
    _parabolas();
    var k = 0;
    for (var q = 0; q < _side; q++) {
      while (_from[k + 1] < q) {
        k++;
      }
      final d = q - _at[k];
      grid[start + q * step] = d * d + _value[_at[k]];
    }
  }

  void _parabolas() {
    var k = 0;
    _at[0] = 0;
    _from[0] = double.negativeInfinity;
    _from[1] = double.infinity;
    for (var q = 1; q < _side; q++) {
      var s = _meet(q, _at[k]);
      while (s <= _from[k]) {
        s = _meet(q, _at[--k]);
      }
      _at[++k] = q;
      _from[k] = s;
      _from[k + 1] = double.infinity;
    }
  }

  double _meet(int q, int p) =>
      (_value[q] + q * q - _value[p] - p * p) / (2 * q - 2 * p);
}
