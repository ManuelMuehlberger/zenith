import 'dart:math';

import '../../models/user_data.dart';
import '../insights_service.dart';
import '../user_service.dart';
import 'insight_data_provider.dart';
import 'insights_timeframe_resolver.dart';

// policy: allow-public-api shared insight provider consumed by the body-weight trend UI.
class WeightTrendProvider implements InsightDataProvider {
  final List<WeightEntry> Function()? weightHistoryProvider;

  WeightTrendProvider({this.weightHistoryProvider});

  @override
  Future<List<InsightDataPoint>> getData({
    required String timeframe,
    required int monthsBack,
    Map<String, dynamic> filters = const {},
  }) async {
    final now = DateTime.now();
    final entries =
        _getWeightHistory()
            .where((entry) => !entry.timestamp.isAfter(now))
            .toList()
          ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    if (entries.isEmpty) {
      return [];
    }

    final grouping = InsightsService.getGroupingForTimeframe(timeframe);
    final slots = InsightsTimeframeResolver.slots(
      referenceDate: entries.last.timestamp,
      monthsBack: monthsBack,
      weeksBack: InsightsTimeframeResolver.weeksBackFor(
        timeframe: timeframe,
        monthsBack: monthsBack,
      ),
      grouping: grouping,
    );
    final points = <InsightDataPoint>[];
    for (final slot in slots) {
      final values = [
        for (final entry in entries)
          if (slot.contains(entry.timestamp))
            UserService.instance.displayWeight(entry.value),
      ];
      if (values.isEmpty && grouping == InsightsGrouping.week) {
        continue;
      }
      points.add(
        InsightDataPoint(
          date: slot.start,
          value: values.lastOrNull ?? 0,
          minValue: values.isEmpty ? 0 : values.reduce(min),
          maxValue: values.isEmpty ? 0 : values.reduce(max),
          count: values.length,
        ),
      );
    }
    return points;
  }

  List<WeightEntry> _getWeightHistory() {
    return weightHistoryProvider?.call() ??
        UserService.instance.currentProfile?.weightHistory ??
        const [];
  }
}
