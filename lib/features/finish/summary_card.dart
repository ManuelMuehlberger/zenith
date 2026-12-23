import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/amounts.dart';

/// The name and the date. The opening shows the same widget in the middle of
/// the screen and moves it here.
class SummaryTitle extends StatelessWidget {
  const SummaryTitle({
    required this.name,
    required this.date,
    required this.look,
    this.style = ZText.title,
    super.key,
  });
  final String name;
  final String date;
  final CoverLook look;

  /// Larger while the cover is built.
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      Semantics(
        header: true,
        child: Text(
          name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: style.copyWith(color: look.ink),
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.3),
        ),
      ),
      Text(date, style: ZText.small.copyWith(color: look.sub)),
    ],
  );
}

/// Minutes, sets and weight lifted, under a line.
class SummaryStats extends StatelessWidget {
  const SummaryStats({
    required this.minutes,
    required this.sets,
    required this.lifted,
    required this.unit,
    required this.look,
    this.editable = true,
    this.inColumns = false,
    this.onEditMinutes,
    super.key,
  });
  final int minutes;
  final int sets;

  /// Null when no weight was lifted, for example with cardio only.
  final String? lifted;

  /// `kg` or `lb`.
  final String unit;
  final CoverLook look;

  /// Shows the pencil beside the minutes. Not while they count up.
  final bool editable;

  /// Keeps one row also with large text, where there is no room below.
  final bool inColumns;
  final VoidCallback? onEditMinutes;

  /// The columns of the design: 1, 0.8 and 1.1 of the width.
  static const _flex = [100, 80, 110];

  static const _figures = [FontFeature.tabularFigures()];

  @override
  Widget build(BuildContext context) {
    final word = minutes == 1 ? 'minute' : 'minutes';
    ZAmount stat(String value, String word) =>
        ZAmount(value, word, color: look.ink, figures: _figures);
    final time = ZAmount(
      '$minutes',
      word,
      color: look.ink,
      figures: _figures,
      pencil: editable,
      changeLabel: 'Workout time, $minutes $word, change',
      onChange: onEditMinutes,
    );
    final stats = [
      time,
      stat('$sets', sets == 1 ? 'set' : 'sets'),
      if (lifted case final lifted?) stat(lifted, '$unit lifted'),
    ];
    // Large text does not fit three columns.
    final wraps =
        !inColumns && MediaQuery.textScalerOf(context).scale(100) >= 130;
    return Container(
      padding: const EdgeInsets.only(top: 14),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: look.line)),
      ),
      child: wraps
          ? Wrap(spacing: 24, runSpacing: 12, children: stats)
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (index, stat) in stats.indexed)
                  Expanded(flex: _flex[index], child: stat),
              ],
            ),
    );
  }
}

/// The card of the workout: name, cover and counters in the colour of the
/// cover.
class SummaryCard extends StatelessWidget {
  const SummaryCard({
    required this.name,
    required this.look,
    required this.title,
    required this.cover,
    required this.stats,
    super.key,
  });
  final String name;
  final CoverLook look;
  final Widget title;
  final Widget cover;
  final Widget stats;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: '$name, finished',
    child: Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 0, 8),
      decoration: BoxDecoration(
        color: look.background,
        gradient: look.gradient,
        borderRadius: const BorderRadius.all(Radius.circular(ZSize.cardCorner)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 18),
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Padding(
                    // The design centres the name a little above the middle.
                    padding: const EdgeInsets.only(bottom: 2),
                    child: title,
                  ),
                ),
                cover,
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.only(right: 20), child: stats),
        ],
      ),
    ),
  );
}
