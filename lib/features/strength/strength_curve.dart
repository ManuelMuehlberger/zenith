import 'package:material_ui/material_ui.dart';

import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/controls.dart';
import 'strength_controller.dart';
import 'strength_texts.dart';

/// The gain in the timeframe, together or split, and the curve since the first
/// workout.
class StrengthCurve extends StatelessWidget {
  const StrengthCurve({
    required this.report,
    required this.frame,
    required this.today,
    required this.controller,
    super.key,
  });
  final StrengthReport report;
  final Timeframe frame;
  final DateTime today;
  final StrengthController controller;

  /// The exercise that stands out, only when split.
  ExerciseStrength? get _one =>
      controller.split ? controller.chosenOf(report) : null;

  List<StrengthPoint> get _points => _one?.points ?? report.together;

  String get _name =>
      _one?.exercise.name ?? report.muscle?.label ?? 'All exercises';

  /// Nothing done twice has no gain and no curve (GR6).
  bool get _repeated => report.gainPercent != null && _points.length > 1;

  String get _gain {
    if (report.gainPercent == null) return repeatFirstText;
    if (!trainedIn(_points.map((p) => p.date), frame, today)) {
      return notTrainedText;
    }
    return percentText(_one == null ? report.gainPercent : _one!.gainPercent);
  }

  String get _span => switch (frame) {
    Timeframe.all when report.together.isNotEmpty =>
      '$_name, since ${monthTitle(report.together.first.date, today)}',
    Timeframe.all => _name,
    _ => '$_name, in ${frame.label}',
  };

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _head(context),
      if (_repeated) ...[const SizedBox(height: 18), _chart()],
      const SizedBox(height: 14),
      Text(
        strengthMeasureText,
        style: ZText.tiny.copyWith(color: context.z.inkSoft),
      ),
      const SizedBox(height: 8),
    ],
  );

  Widget _head(BuildContext context) {
    // Words in place of a number are set smaller.
    final number = _gain.endsWith('%') || _gain == 'Same';
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 5,
            children: [
              Text(
                _gain,
                style: number ? ZText.title.copyWith(height: 1) : ZText.label,
                textScaler: number
                    ? MediaQuery.textScalerOf(
                        context,
                      ).clamp(maxScaleFactor: 1.3)
                    : null,
              ),
              Text(
                _span,
                style: ZText.small.copyWith(color: context.z.inkSoft),
              ),
            ],
          ),
          // The segments would otherwise take the whole line. They are only as
          // wide as their labels, so that they end at the card's inner edge.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: ZSegments<bool>(
              choices: const [
                ZChoice(false, 'Together'),
                ZChoice(true, 'Split'),
              ],
              selected: controller.split,
              onChanged: controller.showSplit,
              hug: true,
              labelPadding: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _chart() => ZLine(
    points: _points,
    others: [
      if (_one case final one?)
        for (final other in report.exercises)
          if (other.exercise.id != one.exercise.id) other.points,
    ],
    highlightFrom: daysBefore(today, daysBack(frame)),
    until: today,
    semanticLabel:
        '$_name, ${percentText(_points.last.percent)} since the first workout',
  );
}
