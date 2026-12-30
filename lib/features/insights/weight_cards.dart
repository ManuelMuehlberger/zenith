import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/breaks.dart';
import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/surfaces.dart';
import '../../ui/training.dart';
import 'insight_card.dart';
import 'insights_data.dart';
import 'weight_graphs.dart';

/// [kg] as the rulers show it.
double _shown(double kg, WeightUnit unit) =>
    (weightIn(kg, unit) * 10).round() / 10;

/// All entries before the latest one.
List<double> _earlier(InsightsData data) => [
  for (final entry in data.weight.entries.take(
    max(0, data.weight.entries.length - 1),
  ))
    _shown(entry.kg, data.unit),
];

/// The change in the timeframe, without an entry in it the day of the latest.
String? _change(InsightsData data) {
  final latest = data.weight.entries.lastOrNull;
  if (latest != null &&
      daysBetween(latest.date, data.today) >= daysBack(data.frame)) {
    return 'on ${monthDayText(latest.date, data.today)}';
  }
  final change = data.weight.changeKg;
  if (change == null) return null;
  final span = changeSpanText(data.frame, data.weight.changeSince, data.today);
  return weightChangeText(change, data.unit, span);
}

/// The narrow card for when there is no ruler to show: without any entry, or
/// while the history is empty.
class WeightRow extends StatelessWidget {
  const WeightRow({required this.data, required this.onTap, super.key});
  final InsightsData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ZCard(
    surface: ZSurface.steel,
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 72),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                const Text('Body weight', style: ZText.label),
                if (data.weight.latestKg case final latest?)
                  Text(
                    bodyWeightText(latest, data.unit),
                    style: ZText.heading.copyWith(height: 1.25),
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 1.3),
                  ),
              ],
            ),
          ),
          CardArrow(context.z.ink),
        ],
      ),
    ),
  );
}

/// 7 days: the ruler across the whole card.
class WeightCard extends StatelessWidget {
  const WeightCard({required this.data, required this.onTap, super.key});
  final InsightsData data;
  final VoidCallback onTap;

  /// The part of the large ruler that the card shows.
  static const _height = 128.0;

  Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: ZSize.cardPadding),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final latest = data.weight.latestKg!;
    final change = _change(data);
    return InsightCard(
      surface: ZSurface.steel,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          const CardTitle('Body weight', inset: ZSize.cardPadding),
          _ruler(context, latest),
          _inset(
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 12,
              children: [
                BigValue(bodyWeightText(latest, data.unit)),
                if (change != null) Text(change, style: ZText.small),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _ruler(BuildContext context, double latest) {
    final pounds = data.unit == WeightUnit.lb;
    // Labels grow with the text, the ruler must not cut them.
    final labels = 108 + MediaQuery.textScalerOf(context).scale(17) * 1.25;
    return SizedBox(
      height: max(_height, labels),
      child: OverflowBox(
        alignment: Alignment.topCenter,
        minHeight: 0,
        maxHeight: double.infinity,
        child: ExcludeSemantics(
          child: ZRuler(
            value: _shown(latest, data.unit),
            grid: const StepGrid(0.1),
            min: pounds ? 44 : 20,
            max: pounds ? 660 : 300,
            major: 10,
            format: numberText,
            label: 'Body weight',
            earlier: _earlier(data),
            large: true,
          ),
        ),
      ),
    );
  }
}

/// 4 weeks and 6 months: half a card with a small ruler or line.
class WeightTile extends StatelessWidget {
  const WeightTile({required this.data, required this.onTap, super.key});
  final InsightsData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final latest = data.weight.latestKg;
    return InsightTile(
      title: 'Body weight',
      surface: ZSurface.steel,
      onTap: onTap,
      graph: latest == null ? null : _graph(latest),
      value: latest == null ? null : bodyWeightText(latest, data.unit),
      note: _change(data),
    );
  }

  Widget _graph(double latest) => data.frame == Timeframe.all
      ? _history()
      : data.frame == Timeframe.months6
      ? Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSize.tilePadding),
          child: _recent(),
        )
      : SmallRuler(value: _shown(latest, data.unit), earlier: _earlier(data));

  /// The entries with a break after them, from the entry [first] on.
  Set<int> _breaks(int first) => {
    for (final rest in breaksIn([
      for (final entry in data.weight.entries) entry.date,
    ], data.today))
      if (rest.after >= first) rest.after - first,
  };

  List<int> _days(List<BodyWeightEntry> entries) => [
    for (final entry in entries) daysBetween(entries.first.date, entry.date),
  ];

  Widget _recent() {
    final entries = data.recentWeights;
    return WeightLine(
      days: _days(entries),
      values: [for (final entry in entries) _shown(entry.kg, data.unit)],
      breaks: _breaks(data.weight.entries.length - entries.length),
    );
  }

  Widget _history() {
    final entries = data.weight.entries;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ZSize.tilePadding),
      child: WeightHistoryLine(
        days: _days(entries),
        breaks: _breaks(0),
        values: [for (final entry in entries) _shown(entry.kg, data.unit)],
        first: bodyWeightText(entries.first.kg, data.unit),
      ),
    );
  }
}
