import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../domain/insights.dart';
import '../../domain/muscle.dart';
import '../../domain/strength_waves.dart';
import '../../theme/palettes.dart';
import '../../ui/card_flight.dart';
import 'strength_texts.dart';
import 'strength_words.dart';

/// Where things lie on the card of the page, in units of a card 366 wide. The
/// numbers are those of the design.
abstract final class WaveLayout {
  static const width = 366.0;

  /// The picture begins here.
  static const graphTop = 90.0;

  /// The highest gain and the start line.
  static const top = 104.0;
  static const bottom = 318.0;

  /// The lowest point of a wave that is shown alone.
  static const soloBottom = 458.0;

  /// The line of the dates below the picture.
  static const dates = bottom + 26;
  static const soloDates = soloBottom + 26;

  /// The part of the card that the picture takes when the legend is below it.
  static const graphHeight = 266.0;

  static double soloX(double share) => 20 + share * 318;
}

/// One exercise as a line, a point and a width for each step.
@immutable
class WaveLine {
  const WaveLine(
    this.points,
    this.widths, {
    required this.color,
    required this.ranked,
    this.alpha = 1,
    this.rests = const {},
    double? edge,
  }) : edge = edge ?? (ranked ? 1 : 0);
  final List<Offset> points;
  final List<double> widths;
  final Color color;

  /// Whether it is a shown wave, on top of the others.
  final bool ranked;
  final double alpha;

  /// The steps in a long time without the exercise, which are only dotted.
  final Set<int> rests;

  /// Whether the line runs from the step before [k] to [k].
  bool joins(int k) => !rests.contains(k) && !rests.contains(k - 1);

  /// A workout between two breaks, which is a single dot.
  bool isAlone(int k) =>
      rests.isNotEmpty &&
      !rests.contains(k) &&
      (k == 0 || rests.contains(k - 1)) &&
      (k == waveSteps || rests.contains(k + 1));

  /// Every other step of a break has a dot.
  bool isDot(int k) => rests.contains(k) && k.isOdd;

  /// How much of the dark edge is there that sets it off from the others.
  final double edge;

  /// The line with [steps] also left out, where a break is folded.
  WaveLine without(Set<int> steps) => steps.isEmpty
      ? this
      : WaveLine(
          points,
          widths,
          color: color,
          ranked: ranked,
          alpha: alpha,
          rests: {...rests, ...steps},
          edge: edge,
        );

  /// The steps between which it goes on in dots across [fold]. A pause of its
  /// own that touches the break is part of it.
  (double, double) bridge(WaveFold fold) {
    var (from, to) = (fold.from.round(), fold.to.round());
    while (from > 0 && rests.contains(from)) {
      from--;
    }
    while (to < waveSteps && rests.contains(to)) {
      to++;
    }
    return (
      from == fold.from.round() ? fold.from : from.toDouble(),
      to == fold.to.round() ? fold.to : to.toDouble(),
    );
  }

  /// Where it passes the step [step], which can lie between two points.
  Offset at(double step) {
    final i = step.floor().clamp(0, points.length - 1);
    final next = math.min(i + 1, points.length - 1);
    return Offset.lerp(points[i], points[next], step - i)!;
  }

  WaveLine fade(double value) => WaveLine(
    points,
    widths,
    color: color,
    ranked: ranked,
    alpha: value,
    rests: rests,
    edge: edge,
  );

  static WaveLine lerp(WaveLine a, WaveLine b, double t) => WaveLine(
    [for (final (i, p) in b.points.indexed) Offset.lerp(a.points[i], p, t)!],
    [
      for (final (i, w) in b.widths.indexed)
        a.widths[i] + (w - a.widths[i]) * t,
    ],
    color: Color.lerp(a.color, b.color, t)!,
    // Its thickness changes along the line until it is a faint one.
    ranked: b.ranked || a.ranked && t < 1,
    alpha: a.alpha + (b.alpha - a.alpha) * t,
    // Where the change begins it looks as it did before.
    rests: t < 0.5 ? a.rests : b.rests,
    edge: a.edge + (b.edge - a.edge) * t,
  );
}

/// A long time without any workout, from the step [from] to the step [to].
@immutable
class WaveFold {
  const WaveFold({
    required this.since,
    required this.from,
    required this.to,
    required this.label,
    required this.days,
    this.open = false,
    this.alpha = 1,
  });

  /// The last workout before it, which tells one break from another.
  final DateTime since;
  final double from;
  final double to;
  final String label;
  final int days;

  /// Whether nothing was done since.
  final bool open;
  final double alpha;

  /// Whether the step [k] lies in it, where no line runs.
  bool hides(int k) =>
      k > from.round() && (k < to.round() || open && k <= waveSteps);

  WaveFold fade(double value) => WaveFold(
    since: since,
    from: from,
    to: to,
    label: label,
    days: days,
    open: open,
    alpha: value,
  );

  static List<WaveFold> lerp(List<WaveFold> a, List<WaveFold> b, double t) {
    WaveFold? find(List<WaveFold> list, DateTime since) =>
        list.where((fold) => fold.since == since).firstOrNull;
    return [
      for (final fold in a)
        if (find(b, fold.since) == null) fold.fade(fold.alpha * (1 - t)),
      for (final fold in b)
        if (find(a, fold.since) case final old?)
          WaveFold(
            since: fold.since,
            from: old.from + (fold.from - old.from) * t,
            to: old.to + (fold.to - old.to) * t,
            label: fold.label,
            days: fold.days,
            open: fold.open,
            alpha: old.alpha + (fold.alpha - old.alpha) * t,
          )
        else
          fold.fade(fold.alpha * t),
    ];
  }
}

/// A horizontal line at a gain, with its percent above it, except at the start.
typedef WaveGrid = ({double y, String? label});

/// One state of the picture.
@immutable
class WaveScene {
  const WaveScene({
    required this.lines,
    required this.hill,
    required this.hillAlpha,
    this.hillRests = const {},
    this.grid = const [],
    this.folds = const [],
    this.crest,
  });

  /// By the id of the exercise, in the order in which they are drawn.
  final Map<String, WaveLine> lines;

  /// The height of the hill at each step.
  final List<double> hill;
  final double hillAlpha;

  /// The steps at which all exercises of the hill rest.
  final Set<int> hillRests;
  final List<WaveGrid> grid;
  final List<WaveFold> folds;

  /// The steps that the folds of the breaks take.
  Set<int> get folded => {
    for (final fold in folds)
      if (fold.alpha >= 0.5)
        for (var k = 0; k <= waveSteps; k++)
          if (fold.hides(k)) k,
  };

  /// The steps at which the dots across the breaks take the place of [line].
  Set<int> bridged(WaveLine line) => {
    if (line.ranked)
      for (final fold in folds)
        if (!fold.open && fold.alpha >= 0.5)
          if (line.bridge(fold) case (final from, final to))
            for (var k = from.floor() + 1; k < to; k++) k,
  };

  /// The line of "Overall" while it is chosen, in front of all others.
  final WaveLine? crest;

  /// The waves of the card on Insights, without edges, hill and lines.
  factory WaveScene.ofCard(List<CardWave> waves) => WaveScene(
    lines: {
      for (final (:id, :color, :points) in waves)
        id: WaveLine(
          [for (final (at, _) in points) at],
          [for (final (_, width) in points) width],
          color: color,
          ranked: true,
          edge: 0,
        ),
    },
    hill: List.filled(waveSteps + 1, WaveLayout.bottom),
    hillAlpha: 0,
  );

  /// Lines of both glide, the others fade in or out where they are.
  static WaveScene lerp(WaveScene a, WaveScene b, double t) => WaveScene(
    lines: {
      for (final MapEntry(:key, value: line) in a.lines.entries)
        if (!b.lines.containsKey(key)) key: line.fade(line.alpha * (1 - t)),
      for (final MapEntry(:key, value: line) in b.lines.entries)
        key: switch (a.lines[key]) {
          final old? => WaveLine.lerp(old, line, t),
          null => line.fade(line.alpha * t),
        },
    },
    hill: [
      for (final (i, y) in b.hill.indexed) a.hill[i] + (y - a.hill[i]) * t,
    ],
    hillAlpha: a.hillAlpha + (b.hillAlpha - a.hillAlpha) * t,
    hillRests: t < 0.5 ? a.hillRests : b.hillRests,
    grid: b.grid,
    folds: WaveFold.lerp(a.folds, b.folds, t),
    crest: switch ((a.crest, b.crest)) {
      (final old?, final line?) => WaveLine.lerp(old, line, t),
      (final old?, null) => old.fade(old.alpha * (1 - t)),
      (null, final line?) => line.fade(line.alpha * t),
      _ => null,
    },
  );
}

/// What the page shows of the strength of its exercises.
class WaveModel {
  WaveModel({
    required this.all,
    required this.span,
    required this.tones,
    this.muscle,
    String? picked,
    this.overallOnly = false,
  }) : about = [
         for (final e in all)
           if (muscle == null || e.exercise.main == muscle) e,
       ],
       picked = all.where((e) => e.exercise.id == picked).firstOrNull,
       grown = anyRepeated(all);

  /// Every exercise with weight.
  final List<ExerciseStrength> all;
  final WaveSpan span;
  final WaveTones tones;
  final Muscle? muscle;

  /// The exercise that is shown alone.
  final ExerciseStrength? picked;
  final bool overallOnly;

  /// Those of the chosen muscle.
  final List<ExerciseStrength> about;

  /// Whether anything was done twice. Before that there is only the start.
  final bool grown;

  double gainOf(ExerciseStrength e, [DateTime? day]) =>
      ratioOn(e, day ?? span.today) / ratioOn(e, span.from) - 1;

  /// The shown waves, the largest gain first.
  late final ranked = () {
    final picks = pickWaves(all, span, muscle: muscle);
    final order =
        [for (final (i, e) in picks.indexed) (e: e, i: i, gain: gainOf(e))]
          ..sort((a, b) {
            final byGain = b.gain.compareTo(a.gain);
            return byGain != 0 ? byGain : a.i - b.i;
          });
    return [for (final entry in order) entry.e];
  }();

  late final Map<String, List<double>> _curves = {};

  List<double> curveOf(ExerciseStrength e) =>
      _curves[e.exercise.id] ??= waveCurve(e, span);

  /// The average of all curves of [about], as a gain.
  late final List<double> overall = averageCurve([
    for (final e in about) curveOf(e),
  ]);

  /// Without anything grown there is nothing to fold.
  late final List<WaveFold> _folds = [
    if (grown)
      for (final (:rest, :from, :to, :open) in span.folds)
        WaveFold(
          since: rest.from,
          from: from,
          to: to,
          label: offText(rest),
          days: rest.days,
          open: open,
        ),
  ];

  /// What the folds hide is theirs, not a pause of one exercise.
  Set<int> _outside(Set<int> rests) => rests.difference({
    for (final k in rests)
      if (_folds.any((fold) => fold.hides(k))) k,
  });

  Set<int> _restsOf(ExerciseStrength e) => _outside(restSteps(e, span));

  late final Set<int> _allRest = _outside(allRestSteps(about, span));

  List<double> _gains(ExerciseStrength e) {
    final curve = curveOf(e);
    return [for (final v in curve) v / curve.first - 1];
  }

  /// The top of the axis, the step between its lines and where a gain lies.
  late final ({double step, double top, double low}) _axis = () {
    var (high, low) = (overall.reduce(math.max), overall.reduce(math.min));
    for (final e in ranked.isEmpty ? about.take(1) : ranked) {
      for (final g in _gains(e)) {
        high = math.max(high, g);
        low = math.min(low, g);
      }
    }
    // Losses need lines too, so the larger of both ways sets the step.
    final most = math.max(high, -low);
    final step = most > 1.2
        ? 0.5
        : most > 0.5
        ? 0.25
        : most > 0.2
        ? 0.1
        : 0.05;
    return (step: step, top: math.max(step, high * 1.04), low: low);
  }();

  double yOf(double gain) {
    final (:step, :top, :low) = _axis;
    final from = WaveLayout.bottom - (low < -0.004 ? 16 : 6);
    return from + (WaveLayout.top - from) * (gain - low) / (top - low);
  }

  static double _x(int step) =>
      step / waveSteps * WaveLayout.width - (step == 0 ? 3 : 0);

  WaveLine _ranked(ExerciseStrength e, int rank) {
    final gains = _gains(e);
    return WaveLine(
      [
        for (final (k, g) in gains.indexed)
          Offset(
            _x(k),
            yOf(g).clamp(WaveLayout.top - 8, WaveLayout.bottom + 4),
          ),
      ],
      [for (final g in gains) 2 + 5.5 * math.max(0, g) / _axis.top],
      color: WavePalette.ranked[rank],
      ranked: true,
      rests: _restsOf(e),
    );
  }

  /// The other waves step back further behind the line of "Overall".
  static const _behindCrest = 0.5;

  /// As thick at each step as the strongest wave, and never thinner than 3.5.
  WaveLine _crest() {
    final strongest = ranked.isEmpty ? null : _ranked(ranked.first, 0).widths;
    return WaveLine(
      [
        for (final (k, g) in overall.indexed)
          Offset(_x(k), yOf(g).clamp(WaveLayout.top - 8, WaveLayout.bottom)),
      ],
      [
        for (var k = 0; k < overall.length; k++)
          math.max(3.5, strongest?[k] ?? 0),
      ],
      color: WavePalette.ranked.first,
      ranked: true,
      rests: _allRest,
    );
  }

  WaveLine _faint(ExerciseStrength e, {double width = 1.4}) {
    final gains = _gains(e);
    return WaveLine(
      [
        for (final (k, g) in gains.indexed)
          Offset(
            _x(k),
            yOf(g).clamp(WaveLayout.top - 8, WaveLayout.bottom + 4),
          ),
      ],
      List.filled(gains.length, width),
      color: tones.faint,
      ranked: false,
      alpha: overallOnly ? _behindCrest : 1,
      rests: _restsOf(e),
    );
  }

  /// The chosen exercise over the whole card, from its least to its most.
  WaveLine _solo(ExerciseStrength e) {
    final curve = curveOf(e);
    final (low, high) = (curve.reduce(math.min), curve.reduce(math.max));
    final room = math.max(high - low, high * 0.06);
    const from = WaveLayout.soloBottom - 30;
    const to = WaveLayout.top + 30;
    return WaveLine(
      [
        for (final (k, v) in curve.indexed)
          Offset(
            WaveLayout.soloX(k / waveSteps),
            from + (to - from) * (v - low) / room,
          ),
      ],
      [for (final v in curve) 2 + 7 * (v - low) / room],
      color: WavePalette.ranked.first,
      ranked: true,
      rests: _restsOf(e),
    );
  }

  Map<String, WaveLine> _lines() {
    if (picked case final one?) return {one.exercise.id: _solo(one)};
    final waves = {
      for (final (rank, e) in ranked.indexed) e.exercise.id: _ranked(e, rank),
    };
    return {
      // The others only without a muscle, and once something has grown.
      if (muscle == null && grown)
        for (final e in all)
          if (!waves.containsKey(e.exercise.id)) e.exercise.id: _faint(e),
      // The last one drawn is the first of the ranking.
      if (overallOnly)
        for (final e in ranked) e.exercise.id: _faint(e)
      else
        for (final id in waves.keys.toList().reversed) id: waves[id]!,
    };
  }

  late final WaveScene scene = WaveScene(
    lines: _lines(),
    hill: [
      for (final g in overall)
        picked != null
            ? WaveLayout.bottom
            : yOf(g).clamp(WaveLayout.top - 8, WaveLayout.bottom),
    ],
    hillAlpha: picked != null || !grown ? 0 : 1,
    hillRests: _allRest,
    grid: _grid(),
    folds: _folds,
    crest: overallOnly && picked == null && grown ? _crest() : null,
  );

  List<WaveGrid> _grid() {
    if (picked != null || !grown) return const [];
    final (:step, :top, :low) = _axis;
    return [
      for (var i = (low / step).ceil(); i * step <= top + 0.001; i++)
        (y: yOf(i * step), label: i == 0 ? null : shareText(i * step)),
    ];
  }

  /// The thickness of the mark of a wave in the legend.
  double markOf(ExerciseStrength e) =>
      3 + 4 * math.max(0, gainOf(e)) / _axis.top;

  /// The exercise whose wave passes closest to [at], within 34.
  ExerciseStrength? hit(Offset at) {
    if (at.dy < WaveLayout.top - 14 || at.dy > WaveLayout.bottom + 14) {
      return null;
    }
    final k = (at.dx / WaveLayout.width * waveSteps).round().clamp(
      0,
      waveSteps,
    );
    ExerciseStrength? best;
    var reach = 34.0;
    if (overallOnly) return null;
    for (final e in ranked) {
      final distance = (scene.lines[e.exercise.id]!.points[k].dy - at.dy).abs();
      if (distance < reach) {
        reach = distance;
        best = e;
      }
    }
    return best;
  }
}
