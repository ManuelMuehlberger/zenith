import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../domain/strength_rings.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/surfaces.dart';
import 'insight_card.dart';
import 'insights_data.dart';
import 'insights_texts.dart';

/// What a card says when nothing was lifted in its timeframe.
({String value, String note}) _pause(InsightsData data) {
  final last = data.strength.together.last.date;
  return (
    value: onPauseText,
    note: 'Last on ${monthDayText(last, data.today)}',
  );
}

bool _paused(InsightsData data) =>
    data.strength.exercises.isNotEmpty && !data.trainedStrength;

/// The gain and the line under it.
({String value, String note}) _words(InsightsData data) {
  if (_paused(data)) return _pause(data);
  final gain = data.strength.gainPercent;
  return (
    value: percentText(gain),
    note: gain == null
        ? repeatFirstText
        : changeSpanText(
            data.frame,
            data.strength.together.first.date,
            data.today,
          ),
  );
}

/// The words below the small rings.
({String value, String note}) _weekWords(InsightsData data) {
  final rings = data.rings!;
  final done = rings.muscles.any((m) => m.trained);
  if (!done) return _pause(data);
  if (rings.exercises.isEmpty) {
    return (value: 'Trained', note: 'without weight');
  }
  if (rings.isFirst) {
    return (value: 'Your start', note: 'more rings to come');
  }
  final gain = rings.gainPercent();
  if (gain == null) return (value: 'New', note: 'nothing to compare yet');
  final value = percentText(gain);
  final note = value.startsWith('+')
      ? 'stronger'
      : value.startsWith('−')
      ? 'weaker'
      : 'as before';
  return (value: value, note: note);
}

/// The growth rings without names and dots. The card says its value.
class _Rings extends StatelessWidget {
  const _Rings(this.data);
  final StrengthRings data;

  static const _most = 150.0;

  /// The part of the drawing with the rings.
  static final _view = Rect.fromCircle(center: RingScene.centre, radius: 117);

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _most),
          child: AspectRatio(
            aspectRatio: 1,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: RingPainter(
                  scene: RingScene.of(data, small: true),
                  view: _view,
                  colors: ringColorsOf(context),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The line of all exercises. The card says its value, so it is only a picture.
class _Curve extends StatelessWidget {
  const _Curve({
    required this.points,
    required this.height,
    required this.today,
    required this.trained,
  });
  final List<StrengthPoint> points;
  final List<DateTime> trained;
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
      trained: trained,
      semanticLabel: 'Strength',
    ),
  );
}

/// 7 days with the growth rings, 4 weeks with the line of the gain.
class StrengthTile extends StatelessWidget {
  const StrengthTile({required this.data, required this.onTap, super.key});
  final InsightsData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rings = data.rings;
    final (:value, :note) = rings == null ? _words(data) : _weekWords(data);
    return InsightTile(
      title: 'Strength',
      surface: ZSurface.night,
      onTap: onTap,
      graph: rings != null ? _Rings(rings) : _line(),
      value: value,
      note: note,
    );
  }

  Widget? _line() =>
      data.frame == Timeframe.days7 ||
          data.strength.gainPercent == null ||
          _paused(data)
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
            trained: data.strength.trained,
          ),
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
    // Without training there is no line and no gain to name.
    final gain = _paused(data) ? null : data.strength.gainPercent;
    final (:value, :note) = _words(data);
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
                trained: data.strength.trained,
              ),
            ),
            const SizedBox(height: 16),
          ],
          ValueWithNote(value, note),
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
