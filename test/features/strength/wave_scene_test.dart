import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/strength_waves.dart';
import 'package:zenith/features/strength/wave_scene.dart';
import 'package:zenith/theme/palettes.dart';

import 'strength_harness.dart';

final _list = [
  strength('a', percent: 60, ago: const [60, 30, 2]),
  strength('b', percent: 20, ago: const [60, 2], main: Muscle.back),
  strength('c', percent: 10, ago: const [60, 2]),
];

WaveModel _model({
  List<ExerciseStrength>? all,
  Muscle? muscle,
  String? picked,
  bool overallOnly = false,
  WaveTones tones = WaveTones.light,
}) {
  final list = all ?? _list;
  return WaveModel(
    all: list,
    span: WaveSpan(list, Timeframe.all, today),
    tones: tones,
    muscle: muscle,
    picked: picked,
    overallOnly: overallOnly,
  );
}

void main() {
  test('ranks the waves by gain and ends the hill at the average', () {
    final model = _model();

    expect(model.ranked.map((e) => e.exercise.id), ['a', 'b', 'c']);
    expect(model.scene.lines['a']!.color, WavePalette.ranked.first);
    // The first of the ranking is drawn last, on top.
    expect(model.scene.lines.keys.last, 'a');
    expect(model.scene.hill.last, closeTo(model.yOf(0.3), 1e-9));
    expect(model.scene.hill.first, closeTo(model.yOf(0), 1e-9));
    expect(model.scene.grid.first.label, isNull);
    expect(model.scene.grid.map((g) => g.label), contains('+25%'));
    expect(model.markOf(model.ranked.first), greaterThan(3));
  });

  test('shows the others faint without a muscle only', () {
    final many = [
      ..._list,
      for (var i = 0; i < 4; i++)
        strength('d$i', percent: 5, ago: const [60, 2]),
    ];
    final all = _model(all: many);
    final chest = _model(all: many, muscle: Muscle.chest);

    expect(all.scene.lines.values.where((l) => !l.ranked), isNotEmpty);
    expect(chest.scene.lines, hasLength(5));
    expect(chest.scene.lines.keys, isNot(contains('b')));
    expect(chest.about, hasLength(6));
  });

  test('fades the waves behind the hill and shows one alone', () {
    final faded = _model(overallOnly: true);
    expect(faded.scene.lines.values.every((l) => !l.ranked), isTrue);
    expect(faded.scene.hillAlpha, 1);
    expect(faded.hit(const Offset(366, 150)), isNull);

    final alone = _model(picked: 'b');
    expect(alone.scene.lines.keys, ['b']);
    expect(alone.scene.hillAlpha, 0);
    expect(alone.scene.grid, isEmpty);
    final line = alone.scene.lines['b']!;
    expect(line.points.first.dx, WaveLayout.soloX(0));
    expect(line.points.first.dy, WaveLayout.soloBottom - 30);
    expect(line.points.last.dy, closeTo(WaveLayout.top + 30, 1e-6));
  });

  test('draws the line of Overall only while it is chosen', () {
    expect(_model().scene.crest, isNull);
    expect(_model(overallOnly: true, picked: 'a').scene.crest, isNull);

    final model = _model(overallOnly: true);
    final crest = model.scene.crest!;
    expect(crest.color, WavePalette.ranked.first);
    expect(crest.points.last.dy, closeTo(model.yOf(0.3), 1e-9));
    expect(crest.widths.last, _model().scene.lines['a']!.widths.last);
    expect(crest.widths.first, 3.5);
    expect(model.scene.lines.values.map((l) => l.alpha), everyElement(0.5));
  });

  test('the line of Overall fades in and out with the change', () {
    final (off, on) = (_model().scene, _model(overallOnly: true).scene);
    expect(WaveScene.lerp(off, on, 0.25).crest!.alpha, 0.25);
    expect(WaveScene.lerp(on, off, 0.25).crest!.alpha, 0.75);
    expect(WaveScene.lerp(on, on, 0.5).crest!.alpha, 1);
    expect(WaveScene.lerp(off, off, 0.5).crest, isNull);
  });

  test('draws losses below the start line', () {
    final model = _model(
      all: [
        strength('a', percent: -30, ago: const [60, 2]),
      ],
    );

    expect(model.scene.hill.last, greaterThan(model.yOf(0)));
    expect(model.scene.hill.last, lessThanOrEqualTo(WaveLayout.bottom));
    expect(model.scene.grid.map((g) => g.label), contains('−20%'));
  });

  test('is flat and bare before anything grew', () {
    final model = _model(
      all: [
        strength('a', percent: null, ago: const [0]),
      ],
    );

    expect(model.grown, isFalse);
    expect(model.scene.hillAlpha, 0);
    expect(model.scene.grid, isEmpty);
    expect(model.scene.lines['a']!.points.last.dy, WaveLayout.bottom - 6);
  });

  test('finds the wave under a tap', () {
    final model = _model();
    final end = model.scene.lines['b']!.points.last;

    expect(model.hit(end)?.exercise.id, 'b');
    expect(model.hit(const Offset(100, 30)), isNull);
  });

  test('glides between two states', () {
    final a = _model().scene;
    final b = _model(muscle: Muscle.back).scene;

    final half = WaveScene.lerp(a, b, 0.5);

    expect(half.lines['a']!.alpha, 0.5);
    expect(
      half.lines['b']!.points.last.dy,
      closeTo(
        (a.lines['b']!.points.last.dy + b.lines['b']!.points.last.dy) / 2,
        1e-9,
      ),
    );
    expect(WaveScene.lerp(a, b, 1).lines['b']!.points, b.lines['b']!.points);
    expect(WaveScene.lerp(b, a, 0.5).lines['c']!.alpha, 0.5);
  });

  test('every line rests in a break, also faint ones and Overall', () {
    final list = [
      for (var i = 0; i < 7; i++)
        strength('e$i', percent: i * 5, ago: const [400, 390, 0]),
    ];
    WaveScene scene({String? picked, bool overallOnly = false}) => WaveModel(
      all: list,
      span: WaveSpan(list, Timeframe.all, today),
      tones: WaveTones.light,
      picked: picked,
      overallOnly: overallOnly,
    ).scene;

    final alone = scene(picked: 'e0').lines['e0']!.rests;
    expect(alone, isNotEmpty);
    final all = scene();
    expect(all.lines.values.where((line) => !line.ranked), isNotEmpty);
    for (final line in all.lines.values) {
      expect(line.rests, alone);
    }
    expect(all.hillRests, alone);
    expect(scene(overallOnly: true).crest!.rests, alone);
    expect(all.lines['e6']!.fade(0.5).rests, alone);
  });

  test('Overall goes on while one of its exercises does', () {
    final list = [
      strength('a', ago: const [400, 390, 0]),
      strength('b', ago: [for (var ago = 420; ago >= 0; ago -= 7) ago]),
    ];
    final scene = WaveModel(
      all: list,
      span: WaveSpan(list, Timeframe.all, today),
      tones: WaveTones.light,
      overallOnly: true,
    ).scene;

    expect(scene.hillRests, isEmpty);
    expect(scene.crest!.rests, isEmpty);
    expect(scene.lines['a']!.rests, isNotEmpty);
    expect(scene.lines['b']!.rests, isEmpty);
  });

  test('a change begins with the breaks it comes from', () {
    final list = [
      strength('a', ago: const [400, 390, 0]),
    ];
    final page = WaveModel(
      all: list,
      span: WaveSpan(list, Timeframe.all, today),
      tones: WaveTones.light,
    ).scene;
    final card = WaveScene.ofCard([
      (
        id: 'a',
        color: WavePalette.text,
        points: [
          for (var k = 0; k <= waveSteps; k++) (const Offset(1, 20), 2.0),
        ],
      ),
    ]);

    final start = WaveScene.lerp(card, page, 0);
    expect(start.lines['a']!.rests, isEmpty);
    expect(start.hillRests, isEmpty);
    final end = WaveScene.lerp(card, page, 1);
    expect(end.lines['a']!.rests, page.lines['a']!.rests);
    expect(end.hillRests, page.hillRests);
  });

  test('the waves of the card become those of the page', () {
    final page = _model().scene;
    final points = [
      for (var k = 0; k <= waveSteps; k++) (const Offset(1, 20), 2.0),
    ];
    final card = WaveScene.ofCard([
      (id: 'a', color: WavePalette.text, points: points),
      (id: 'gone', color: WavePalette.text, points: points),
    ]);
    expect(card.hillAlpha, 0);
    expect(card.lines['a']!.edge, 0);

    final half = WaveScene.lerp(card, page, 0.5);
    expect(half.lines['a']!.edge, 0.5);
    expect(
      half.lines['a']!.points.last,
      Offset.lerp(const Offset(1, 20), page.lines['a']!.points.last, 0.5),
    );
    expect(half.lines['gone']!.alpha, 0.5);
  });

  test('a wave keeps its changing thickness until it is a faint line', () {
    final from = _model().scene.lines['a']!;
    final to = _model(overallOnly: true).scene.lines['a']!;

    expect(to.ranked, isFalse);
    expect(WaveLine.lerp(from, to, 0.9).ranked, isTrue);
    expect(WaveLine.lerp(from, to, 1).ranked, isFalse);
  });

  test('the others are as faint as the appearance wants', () {
    final many = [
      ..._list,
      for (var i = 0; i < 4; i++)
        strength('d$i', percent: 5, ago: const [60, 2]),
    ];
    for (final tones in [WaveTones.light, WaveTones.dark]) {
      final faint = _model(
        all: many,
        tones: tones,
      ).scene.lines.values.where((line) => !line.ranked);
      expect(faint, isNotEmpty);
      expect(faint.map((line) => line.color), everyElement(tones.faint));
    }
  });

  test('the dots across a break take in a pause that touches it', () {
    WaveLine line(Set<int> rests, {bool ranked = true}) => WaveLine(
      [for (var k = 0; k <= waveSteps; k++) Offset(k.toDouble(), 0)],
      List.filled(waveSteps + 1, 3),
      color: WavePalette.ranked.first,
      ranked: ranked,
      rests: rests,
    );
    final fold = WaveFold(
      since: today,
      from: 20,
      to: 31,
      label: '5 months off',
      days: 150,
    );
    final scene = WaveScene(
      lines: const {},
      hill: const [],
      hillAlpha: 1,
      folds: [fold],
    );

    expect(line(const {}).bridge(fold), (20, 31));
    // One pause ends in the break, the other lies apart from it.
    final paused = line(const {5, 6, 18, 19, 20, 31, 32});
    expect(paused.bridge(fold), (17, 33));
    expect(scene.bridged(paused), {for (var k = 18; k < 33; k++) k});
    expect(scene.bridged(line(const {}, ranked: false)), isEmpty);
  });

  test('folds a break, which glides to another timeframe', () {
    final list = [
      strength('a', percent: 40, ago: const [300, 290, 40, 2]),
    ];
    final trained = [for (final p in list.single.points) p.date];
    WaveModel model(Timeframe frame) => WaveModel(
      all: list,
      span: WaveSpan(list, frame, today, trained: trained),
      tones: WaveTones.light,
    );
    final all = model(Timeframe.all).scene;
    final months = model(Timeframe.months6).scene;
    final fold = all.folds.single;

    expect(fold.label, '8 months off');
    expect(fold.open, isFalse);
    // What the fold hides is not a pause of the exercise.
    expect(all.hillRests.intersection(all.folded), isEmpty);
    expect(all.lines['a']!.rests.intersection(all.folded), isEmpty);
    expect(all.folded, contains(fold.from.round() + 1));
    expect(all.lines['a']!.without(all.folded).joins(fold.to.round()), isFalse);

    final between = WaveScene.lerp(all, months, 0.5).folds.single;
    expect(between.from, (fold.from + months.folds.single.from) / 2);
    final line = all.lines['a']!;
    expect(line.at(0.5).dx, (line.points[0].dx + line.points[1].dx) / 2);
    final gone = WaveFold.lerp(all.folds, const [], 0.25).single;
    expect(gone.alpha, 0.75);
    expect(WaveFold.lerp(const [], all.folds, 0.25).single.alpha, 0.25);
  });
}
