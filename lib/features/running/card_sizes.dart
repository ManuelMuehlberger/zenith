import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';

/// The padding of the card left and right of its content.
const cardPad = 20.0;

/// Above the name of the exercise.
const cardTopPad = 18.0;

/// The height of the number fields.
const fieldHeight = 72.0;

/// The height of the fields while a sheet is open.
const smallFieldHeight = 64.0;

/// The circle with the number of a set, and the room beside it.
const markSize = 28.0;
const markGap = 14.0;

/// The room for the dots of the exercise options beside the name.
const _options = 34.0;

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

  /// The name of the exercise, two lines at most, beside the options.
  double title(String name) => max(
    ZSize.touch,
    _measure(name, ZText.heading, width: _inner - _options, lines: 2).height,
  );

  double get button => max(ZSize.button, line(ZText.label) + 16);

  /// The gap above the button, the button and the room below it.
  double get foot => button + 40;

  /// A set that is not the active one. With many sets they stand closer.
  double setLine(int sets) =>
      max(sets > 5 ? 42 : 48, line(ZText.label) + (sets > 5 ? 8 : 16));

  /// True when "Goal" and "Last time" do not fit beside each other.
  bool stacksGoal(String goal, String? last) {
    if (last == null) return false;
    final width =
        _measure(goal, ZText.small).width + _measure(last, ZText.small).width;
    return width + 20 > _inner - markSize - markGap;
  }

  /// The line with "Goal" and "Last time".
  double goal(String goal, String? last) {
    final lines = stacksGoal(goal, last) ? 2 : 1;
    return max(markSize, lines * line(ZText.small));
  }

  /// The active set: goal, fields and the room around them.
  double activeSet(String goalText, String? last) =>
      max(140, goal(goalText, last) + 10 + fieldHeight + 30);

  /// The break: the large time, with the next set beside it.
  double get clock => max(76, line(ZText.small) + line(ZText.label) + 16);

  /// The card with "All sets done".
  double allDone(String text) => max(
    190,
    44 + _measure(text, ZText.title, width: _inner).height + 20 + foot,
  );
}
