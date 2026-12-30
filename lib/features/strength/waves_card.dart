import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../domain/muscle.dart';
import '../../domain/profile.dart';
import '../../domain/strength_waves.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/card_flight.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import 'strength_controller.dart';
import 'strength_glow.dart';
import 'strength_legend.dart';
import 'strength_words.dart';
import 'wave_scene.dart';
import 'waves_flight.dart';
import 'waves_graph.dart';

/// The one dark card of the strength page: the gain, the waves or the figure,
/// and the muscles.
class WavesCard extends StatefulWidget {
  const WavesCard({
    required this.exercises,
    required this.frame,
    required this.today,
    required this.unit,
    required this.shape,
    required this.controller,
    this.trained = const [],
    super.key,
  });

  /// Every exercise with weight.
  final List<ExerciseStrength> exercises;

  /// When any workout was done, oldest first.
  final List<DateTime> trained;
  final Timeframe frame;
  final DateTime today;
  final WeightUnit unit;
  final FigureShape shape;
  final StrengthController controller;

  /// The legend and the picture take this together.
  static const _bodyHeight = 412.0;

  @override
  State<WavesCard> createState() => _WavesCardState();
}

class _WavesCardState extends State<WavesCard> {
  WaveModel? _model;
  Object? _made;
  var _now = 1.0;

  /// Worked out again only when what is shown changed.
  WaveModel get _current {
    final controller = widget.controller;
    final tones = context.art.waves;
    final made = (
      widget.exercises,
      widget.frame,
      widget.today.day,
      controller.muscle,
      controller.picked,
      controller.overallOnly,
      tones,
    );
    if (made != _made) {
      _made = made;
      _now = 1;
      _model = WaveModel(
        all: widget.exercises,
        span: WaveSpan(
          widget.exercises,
          widget.frame,
          widget.today,
          trained: widget.trained,
          // The picture of one exercise is narrower.
          fold: controller.picked == null ? foldSteps : foldSteps + 1,
        ),
        tones: tones,
        muscle: controller.muscle,
        picked: controller.picked,
        overallOnly: controller.overallOnly,
      );
    }
    return _model!;
  }

  DateTime? _past(WaveModel model) =>
      _now > 0.995 ? null : model.span.dayAt(_now);

  @override
  Widget build(BuildContext context) {
    final model = _current;
    return CardLanding(
      tag: 'strength',
      flight: _flight,
      child: _card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _head(context, model),
            // Without any weight the card is only its words.
            if (model.all.isEmpty)
              const SizedBox(height: 18)
            else ...[
              AnimatedSwitcher(
                duration: ZMotion.calm(context)
                    ? Duration.zero
                    : ZMotion.waveTurn,
                child: widget.controller.figure
                    ? _figure(model)
                    : _waves(model),
              ),
              _chips(model),
            ],
          ],
        ),
      ),
    );
  }

  Widget _card(Widget child) => ClipRRect(
    borderRadius: const BorderRadius.all(Radius.circular(ZSize.cardCorner)),
    child: ColoredBox(
      color: context.art.waves.ground,
      child: DefaultTextStyle.merge(
        style: ZText.body.copyWith(color: WavePalette.text),
        child: child,
      ),
    ),
  );

  /// Between the card on Insights and this one: the waves of the one become
  /// those of the other, the words of the one give way to those of the other.
  Widget _flight(BuildContext context, Animation<double> at, CardFace face) {
    final model = _current;
    final figure = widget.controller.figure;
    final last = CardLanding.during(at, 0.85, 1);
    return _card(
      Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FadeTransition(
                  opacity: CardLanding.during(at, 0.5, 1),
                  child: _head(context, model),
                ),
                Stack(
                  children: [
                    // The figure has no waves to go to, so they give way.
                    FadeTransition(
                      opacity: figure
                          ? ReverseAnimation(CardLanding.during(at, 0.4, 0.8))
                          : const AlwaysStoppedAnimation(1),
                      child: WavesFlight(
                        at: at,
                        from: WaveScene.ofCard(face.waves),
                        model: model,
                        dates: datesOf(model),
                        ends: endsOf(model, widget.unit),
                      ),
                    ),
                    FadeTransition(
                      opacity: last,
                      child: figure ? _figure(model) : _below(model),
                    ),
                  ],
                ),
                FadeTransition(opacity: last, child: _chips(model)),
              ],
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: LeavingWords(at: at, child: face.words),
          ),
        ],
      ),
    );
  }

  /// The legend where it lies below the waves, which [_flight] draws itself.
  Widget _below(WaveModel model) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: WavesCard._bodyHeight),
    child: model.picked != null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: WaveLayout.graphHeight),
            child: _legend(model),
          ),
  );

  Widget _legend(WaveModel model) => StrengthLegend(
    model: model,
    day: _past(model) ?? model.span.today,
    unit: widget.unit,
    onOverall: widget.controller.toggleOverall,
    onExercise: widget.controller.toggleExercise,
  );

  Widget _head(BuildContext context, WaveModel model) {
    final headline = headlineOf(
      model,
      frame: widget.frame,
      unit: widget.unit,
      past: _past(model),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: WaveLayout.graphTop),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 66, 0),
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      headline.value,
                      style: ZText.total.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      textScaler: MediaQuery.textScalerOf(
                        context,
                      ).clamp(maxScaleFactor: 1.3),
                    ),
                  ),
                  Text(headline.note, style: ZText.small),
                ],
              ),
            ),
          ),
          if (model.all.isNotEmpty)
            Positioned(top: 12, right: 10, child: _button()),
        ],
      ),
    );
  }

  /// Closes the exercise that is shown alone, else switches waves and figure.
  Widget _button() {
    final controller = widget.controller;
    final (icon, label, tap) = controller.picked != null
        ? (ZIcon.close, 'Close', controller.close)
        : controller.figure
        ? (ZIcon.waves, 'Show waves', controller.toggleFigure)
        : (ZIcon.figure, 'Show muscles', controller.toggleFigure);
    return ZTap(
      label: label,
      onTap: tap,
      corner: ZSize.headerButton / 2,
      onDark: true,
      child: Container(
        width: ZSize.headerButton,
        height: ZSize.headerButton,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: context.z.nightRaised,
          shape: BoxShape.circle,
        ),
        child: ZGlyph(icon, color: WavePalette.text),
      ),
    );
  }

  Widget _figure(WaveModel model) => ConstrainedBox(
    key: const ValueKey('figure'),
    constraints: const BoxConstraints(minHeight: WavesCard._bodyHeight),
    child: StrengthGlow(
      shape: widget.shape,
      gains: muscleGains(model.all, model.span),
      selected: model.muscle,
      grown: model.grown,
      onMuscle: widget.controller.toggleMuscle,
    ),
  );

  Widget _waves(WaveModel model) {
    final solo = model.picked != null;
    return ConstrainedBox(
      key: const ValueKey('waves'),
      constraints: const BoxConstraints(minHeight: WavesCard._bodyHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WavesGraph(
            model: model,
            height: solo ? WavesCard._bodyHeight : WaveLayout.graphHeight,
            now: _now,
            onNow: model.grown && model.about.isNotEmpty
                ? (value) => setState(() => _now = value)
                : null,
            dates: datesOf(model),
            ends: endsOf(model, widget.unit),
            label: pictureText(model, widget.unit),
            value: (now) => now > 0.995 ? 'Today' : dayOrBreak(model, now),
            onTapAt: (at) => _tap(model, at),
          ),
          if (!solo) _legend(model),
        ],
      ),
    );
  }

  void _tap(WaveModel model, Offset at) {
    if (model.picked != null) return widget.controller.close();
    if (model.hit(at) case final exercise?) {
      widget.controller.toggleExercise(exercise.exercise.id);
    }
  }

  /// Room for the chips stays without them, so that the card keeps its height.
  Widget _chips(WaveModel model) {
    final muscles = {for (final e in model.all) ?e.exercise.main};
    final muscle = model.muscle;
    final shown = muscles.length > 1 || muscle != null;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 58),
      child: !shown
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(0, 4, 0, 10),
              child: ZChips<Muscle?>(
                choices: [
                  const ZChoice(null, 'All'),
                  for (final group in Muscle.values)
                    if (muscles.contains(group) || group == muscle)
                      ZChoice(group, group.label),
                ],
                selected: muscle,
                onChanged: widget.controller.showMuscle,
                onDark: true,
                padding: const EdgeInsets.symmetric(horizontal: 18),
              ),
            ),
    );
  }
}
