import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/surfaces.dart';
import 'insight_card.dart';
import 'insights_data.dart';
import 'insights_texts.dart';

/// The line under the gain.
String _note(InsightsData data) {
  if (data.strength.gainPercent == null) return repeatFirstText;
  if (!data.trainedStrength) return notTrainedText;
  if (data.frame != Timeframe.days7) {
    return changeSpanText(
      data.frame,
      data.strength.together.first.date,
      data.today,
    );
  }
  return switch (data.topGain) {
    final gain? => '${gain.name} ${gain.change}',
    null => noGainsText,
  };
}

/// The line of all exercises. The card says its value, so it is only a picture.
class _Curve extends StatelessWidget {
  const _Curve({
    required this.points,
    required this.height,
    required this.today,
  });
  final List<StrengthPoint> points;
  final double height;
  final DateTime today;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ZLine(
      points: points,
      highlightFrom: today,
      height: height,
      axes: false,
      onDark: true,
      until: today,
      semanticLabel: 'Strength',
    ),
  );
}

/// 7 days and 4 weeks: the gain, over 4 weeks with its line.
class StrengthTile extends StatelessWidget {
  const StrengthTile({required this.data, required this.onTap, super.key});
  final InsightsData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InsightTile(
    title: 'Strength',
    surface: ZSurface.night,
    onTap: onTap,
    graph: data.frame == Timeframe.days7 || data.strength.gainPercent == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(
              left: ZSize.tilePadding,
              right: ZSize.tilePadding + 4,
            ),
            child: _Curve(
              points: data.recentStrength,
              height: 60,
              today: data.today,
            ),
          ),
    value: percentText(data.strength.gainPercent),
    note: _note(data),
  );
}

/// 6 months: the whole line and the exercise that gained most.
class StrengthMonthsCard extends StatelessWidget {
  const StrengthMonthsCard({
    required this.data,
    required this.onTap,
    super.key,
  });
  final InsightsData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gain = data.strength.gainPercent;
    // The largest share whose weight is also higher as it is shown. A loss is
    // no gain to name.
    final biggest = data.strength.exercises
        .where(
          (e) =>
              e.gainPercent != null &&
              shownEstimate(e.toKg, data.unit) >
                  shownEstimate(e.fromKg, data.unit),
        )
        .firstOrNull;
    return InsightCard(
      surface: ZSurface.night,
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(
        ZSize.cardPadding,
        16,
        ZSize.cardPadding,
        18,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const CardTitle('Strength'),
          const SizedBox(height: 16),
          if (gain != null) ...[
            Padding(
              padding: const EdgeInsets.only(right: ZSize.cardPadding),
              child: _Curve(
                points: data.recentStrength,
                height: 92,
                today: data.today,
              ),
            ),
            const SizedBox(height: 16),
          ],
          ValueWithNote(percentText(gain), _note(data)),
          if (gain != null && biggest != null) ...[
            const SizedBox(height: 12),
            _biggest(context, biggest),
          ],
        ],
      ),
    );
  }

  Widget _biggest(BuildContext context, ExerciseStrength best) => Container(
    padding: const EdgeInsets.only(top: 12),
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: context.z.nightRaised)),
    ),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 12,
      children: [
        Text(
          'Biggest gain',
          style: ZText.small.copyWith(color: context.z.onNightSoft),
        ),
        Text(
          '${best.exercise.name} '
          '${estimateChangeText(best.fromKg, best.toKg, data.unit)}',
          style: ZText.smallStrong,
        ),
      ],
    ),
  );
}
