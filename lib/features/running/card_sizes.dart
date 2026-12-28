import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/set_kind.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/training/number_field.dart';

// policy: allow-public-api the card sizes by these heights
export '../../ui/training/number_field.dart' show fieldHeight, smallFieldHeight;

/// The padding of the card left and right of its content.
const cardPad = 20.0;

/// Above the name of the exercise.
const cardTopPad = 18.0;

/// The circle with the number of a set, and the room beside it.
const markSize = 28.0;
const markGap = 14.0;

/// The arrow at the right edge of each expandable set.
const setArrowSize = 20.0;
const goalGap = 10.0;
const arrowGap = 6.0;

/// Around the fields of an open coming set, and between them and its small
/// line.
const openSetPad = 10.0;
const openSetGap = 6.0;

/// A kind in the small line: the room beside and around its word, and between
/// two of them.
const _chipSides = 26.0;
const _chipEnds = 14.0;
const _chipGap = 2.0;

/// The room for the dots of the exercise options beside the name.
const _options = 34.0;

/// The still medal of a new best beside the name, and the room before it.
const smallMedal = 48.0;
const _medalGap = 8.0;

/// The turning medal of the break: its sizes, the room beside its words and
/// around the whole part.
const _medal = 176.0;
const _leastMedal = 96.0;
const medalTextGap = 12.0;
const _medalPad = 32.0;

/// Measures what the card needs, so that it grows with the text.
class CardSizes {
  CardSizes(BuildContext context, {required this.cardWidth})
    : _scaler = MediaQuery.textScalerOf(context),
      _base = DefaultTextStyle.of(context).style;

  final double cardWidth;
  final TextScaler _scaler;
  final TextStyle _base;

  double get _inner => cardWidth - 2 * cardPad;

  Size _measure(String text, TextStyle style, {double? width, int? lines}) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: _base.merge(style)),
      textDirection: TextDirection.ltr,
      textScaler: _scaler,
      maxLines: lines,
    )..layout(maxWidth: width ?? double.infinity);
    final size = painter.size;
    painter.dispose();
    return size;
  }

  /// The height of one line of [style].
  double line(TextStyle style) => _measure('0', style).height;

  /// The name of the exercise, two lines at most, beside the options. With
  /// [best] the line about the best stands below it and the small medal beside
  /// it. The room is kept while the wheel turns, so that the card stays still.
  double title(String name, {bool best = false}) {
    final medal = best && fitsSmallMedal(name) ? smallMedal + _medalGap : 0.0;
    final text = _measure(
      name,
      ZText.heading,
      width: _inner - _options - medal,
      lines: 2,
    );
    return max(ZSize.touch, text.height + (best ? line(ZText.small) : 0));
  }

  /// Not where it would break a word of the name.
  bool fitsSmallMedal(String name) =>
      _longestWord(name, ZText.heading) <=
      _inner - _options - smallMedal - _medalGap;

  double _longestWord(String text, TextStyle style) => text
      .split(' ')
      .fold(0, (widest, word) => max(widest, _measure(word, style).width));

  /// The turning medal beside [words] in at most [room]: its side and the
  /// height of the part. [whole] must not wrap. Null when it does not fit, also
  /// not smaller.
  ({double size, double height})? medalPart(
    List<(String, TextStyle)> words, {
    required String whole,
    required double room,
  }) {
    final least = words.fold(
      _measure(whole, ZText.label).width,
      (widest, word) => max(widest, _longestWord(word.$1, word.$2)),
    );
    final size = [
      _medal,
      _inner - medalTextGap - least,
      room - _medalPad,
    ].reduce(min);
    if (size < _leastMedal) return null;
    final width = _inner - medalTextGap - size;
    final text = words.fold(
      10.0,
      (sum, word) => sum + _measure(word.$1, word.$2, width: width).height,
    );
    if (text + _medalPad > room) return null;
    return (size: size, height: max(size, text) + _medalPad);
  }

  double get button => max(ZSize.button, line(ZText.label) + 16);

  /// The gap above the button, the button and the room below it.
  double get foot => button + 40;

  /// The small line with the kinds of a set, which wraps with large text.
  /// With [bin] the bin takes its room at the right end.
  double kinds({required bool bin}) {
    final room = _inner - (bin ? ZSize.touch : 0);
    var height = 0.0;
    var row = 0.0;
    var used = 0.0;
    for (final kind in SetKind.values) {
      final text = _measure(
        kind.label,
        ZText.smallStrong,
        width: max(0, room - _chipSides),
      );
      final width = max(ZSize.touch, text.width + _chipSides);
      if (used > 0 && used + _chipGap + width > room) {
        height += row;
        row = 0;
        used = 0;
      }
      used += (used > 0 ? _chipGap : 0) + width;
      row = max(row, max(ZSize.touch, text.height + _chipEnds));
    }
    return height + row;
  }

  /// A set that is not the active one. With many sets they stand closer.
  double setLine(int sets) =>
      max(sets > 5 ? 42 : 48, line(ZText.label) + (sets > 5 ? 8 : 16));

  /// True when "Goal" and "Last time" do not fit beside each other.
  bool stacksGoal(String goal, String? last) {
    if (last == null) return false;
    final width =
        _measure(goal, ZText.small).width + _measure(last, ZText.small).width;
    return width + goalGap >
        _inner - markSize - setArrowSize - markGap - arrowGap;
  }

  /// The line with "Goal" and "Last time".
  double goal(String goal, String? last) {
    final lines = stacksGoal(goal, last) ? 2 : 1;
    // The whole row is a button.
    return max(ZSize.touch, lines * line(ZText.small));
  }

  /// The active set: goal, fields and the room around them.
  double activeSet(String goalText, String? last) =>
      max(140, goal(goalText, last) + 10 + fieldHeight + 14);

  /// The break: the large time, with the next set beside it.
  double get clock => max(76, line(ZText.small) + line(ZText.label) + 16);

  /// The card with "All sets done".
  double allDone(String text) => max(
    190,
    44 + _measure(text, ZText.title, width: _inner).height + 20 + foot,
  );
}
