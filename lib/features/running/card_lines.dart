import 'dart:math';

/// One line of the sets in the card.
sealed class CardLine {
  const CardLine();
}

/// A set, by its place among all sets.
class SetLine extends CardLine {
  const SetLine(this.index);
  final int index;
}

/// Logged sets folded into one line: "3 sets done".
class DoneLine extends CardLine {
  const DoneLine(this.count);
  final int count;
}

/// Following sets folded into one line: "and 2 more".
class MoreLine extends CardLine {
  const MoreLine(this.count);
  final int count;
}

/// The lines of the sets in [room]. The [active] set and the [open] one stay.
/// When not all fit, logged ones fold into one line, then following ones into
/// another. What still does not fit is scrolled.
List<CardLine> cardLines({
  required List<bool> logged,
  required int active,
  required double room,
  required double lineHeight,
  required double activeHeight,
  int? open,
}) {
  final all = [for (var i = 0; i < logged.length; i++) SetLine(i)];
  double height(int lines) => activeHeight + (lines - 1) * lineHeight;
  if (height(all.length) <= room) return all;

  final done = [
    for (var i = 0; i < logged.length; i++)
      if (i != active && logged[i]) i,
  ];
  final fold = done.length > 1;
  final folded = <CardLine>[
    for (final (i, line) in all.indexed)
      if (fold && done.first == i)
        DoneLine(done.length)
      else if (!fold || !done.contains(i))
        line,
  ];
  if (height(folded.length) <= room) return folded;

  final at = folded.indexWhere((l) => l is SetLine && l.index == active);
  final after = folded.length - at - 1;
  // How far the lines after the active set must go to hold the open one.
  final held = folded.indexWhere((l) => l is SetLine && l.index == open);
  final keep = max(0, held - at);
  if (after - keep < 2) return folded;
  // The line "and N more" takes the place of one set.
  var shown = after - 2;
  while (shown > keep && height(at + shown + 2) > room) {
    shown--;
  }
  return [...folded.take(at + 1 + shown), MoreLine(after - shown)];
}
