import 'package:material_ui/material_ui.dart';

import '../../domain/calendar.dart';
import '../../domain/weight_points.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/filled_column.dart';
import '../../ui/surfaces.dart';
import 'history_chart.dart';
import 'weight_data.dart';

/// One day or average by its number and name, how the weight changed, and the
/// chart. Needs at least one entry.
///
/// Looking back changes nothing. Only a chosen day offers to change it, and an
/// average offers the days behind it.
class HistoryCard extends StatefulWidget {
  const HistoryCard({
    required this.data,
    required this.onChange,
    required this.onZoom,
    required this.onBack,
    super.key,
  });
  final WeightData data;

  /// A chosen day is to be changed.
  final ValueChanged<WeightPoint> onChange;

  /// The days of an average are to be shown.
  final ValueChanged<WeightPoint> onZoom;

  /// Leaves the days of an average, null outside of one.
  final VoidCallback? onBack;

  @override
  State<HistoryCard> createState() => _HistoryCardState();
}

class _HistoryCardState extends State<HistoryCard> {
  /// Null shows the latest point.
  int? _selected;

  @override
  void didUpdateWidget(HistoryCard old) {
    super.didUpdateWidget(old);
    final (before, now) = (old.data, widget.data);
    if (before == now || _selected == null) return;
    // Another weight of a past day keeps it chosen. After all else, such as a
    // save for today or another timeframe, the latest point is shown.
    final day = before.points[_selected!].from;
    final same =
        before.window.from == now.window.from &&
        before.window.to == now.window.to &&
        daysBetween(before.today, now.today) == 0 &&
        before.entries.last.date == now.entries.last.date &&
        before.entries.last.kg == now.entries.last.kg;
    final index = now.points.indexWhere((point) => point.from == day);
    _selected = same && index >= 0 ? index : null;
  }

  @override
  Widget build(BuildContext context) => ZCard(
    surface: ZSurface.night,
    padding: const EdgeInsets.only(top: 16, bottom: 14),
    child: FilledColumn(
      fills: 1,
      gap: 12,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSize.cardPadding),
          child: AnimatedSwitcher(
            duration: ZMotion.calm(context) ? Duration.zero : ZMotion.waveTurn,
            // One is gone before the other comes.
            switchInCurve: const Interval(0.45, 1),
            switchOutCurve: const Interval(0.55, 1),
            layoutBuilder: (current, old) => Stack(
              alignment: Alignment.topLeft,
              children: [
                for (final child in old)
                  Positioned(top: 0, left: 0, right: 0, child: child),
                ?current,
              ],
            ),
            // Another timeframe fades in. A chosen point is there at once.
            child: KeyedSubtree(
              key: ValueKey((widget.data.window.from, widget.data.window.step)),
              child: _top(),
            ),
          ),
        ),
        HistoryChart(
          data: widget.data,
          selected: _selected,
          onSelected: (index) => setState(() => _selected = index),
        ),
      ],
    ),
  );

  Widget _top() {
    final data = widget.data;
    final shown = _selected ?? data.points.length - 1;
    return Container(
      width: double.infinity,
      // As high with a button as without, so that the chart stands still.
      constraints: const BoxConstraints(minHeight: 60),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 5,
            children: [
              Text(
                data.amount(data.shown(data.points[shown].kg)),
                style: ZText.total.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.3),
              ),
              Text(data.nameOf(shown), style: ZText.small),
            ],
          ),
          ?_side(data),
        ],
      ),
    );
  }

  Widget? _side(WeightData data) {
    if (_selected case final index?) {
      final point = data.points[index];
      return point.step == WeightStep.day
          ? _button('Change', () => widget.onChange(point))
          : _button('See days', () => widget.onZoom(point));
    }
    if (widget.onBack case final back?) return _button('Back', back);
    final change = data.change;
    if (change == null) return null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 3,
      children: [
        Text(change.$1, style: ZText.label),
        Text(change.$2, style: ZText.small),
      ],
    );
  }

  Widget _button(String label, VoidCallback onPressed) => ZSmallButton(
    label,
    kind: ZSmallKind.raised,
    onPressed: onPressed,
    onDark: true,
  );
}
