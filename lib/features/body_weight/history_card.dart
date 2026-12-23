import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/surfaces.dart';
import 'history_chart.dart';
import 'weight_data.dart';

/// One entry by its number and day, the change of the timeframe and all
/// entries as a line. Needs at least one entry.
class HistoryCard extends StatefulWidget {
  const HistoryCard({required this.data, super.key});
  final WeightData data;

  @override
  State<HistoryCard> createState() => _HistoryCardState();
}

class _HistoryCardState extends State<HistoryCard> {
  /// Null shows the latest entry.
  int? _selected;

  @override
  void didUpdateWidget(HistoryCard old) {
    super.didUpdateWidget(old);
    // Data is read anew only after a change, such as a save: back to the latest.
    if (old.data != widget.data) _selected = null;
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final shown = _selected ?? data.entries.length - 1;
    final soft = ZText.small.copyWith(color: context.z.inkSoft);
    return ZCard(
      padding: const EdgeInsets.fromLTRB(
        ZSize.cardPadding,
        16,
        ZSize.cardPadding,
        14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 12,
            children: [
              Semantics(
                header: true,
                child: const Text('History', style: ZText.label),
              ),
              if (data.changeText case final change?) Text(change, style: soft),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 8,
            children: [
              Text(
                data.amount(data.values[shown]),
                style: ZText.heading.copyWith(
                  height: 1.1,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(data.dayOf(shown), style: soft),
            ],
          ),
          const SizedBox(height: 12),
          HistoryChart(
            data: data,
            selected: _selected,
            onSelected: (index) => setState(() => _selected = index),
          ),
        ],
      ),
    );
  }
}
