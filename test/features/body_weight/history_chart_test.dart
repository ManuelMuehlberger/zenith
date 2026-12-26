import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/body_weight/history_chart.dart';
import 'package:zenith/features/body_weight/weight_data.dart';
import 'package:zenith/features/body_weight/weight_scene.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../../helpers/contrast.dart';
import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'body_weight_harness.dart';

const _width = 366.0;

WeightData _data(
  List<BodyWeightEntry> entries, [
  Timeframe frame = Timeframe.all,
]) => WeightData.read(WeightBook(entries: entries).stores, frame);

/// From one timeframe to another, [at] a moment of the way.
HistoryPainter _painter(
  WeightData to, {
  WeightData? from,
  double at = 1,
  double least = 0,
  TextScaler scaler = TextScaler.noScaling,
}) => HistoryPainter(
  from: (from ?? to).scene(null),
  to: to.scene(null),
  at: AlwaysStoppedAnimation(at),
  breaks: to.breaks,
  colors: ZColors.light,
  scaler: scaler,
  least: least,
);

List<({String text, double from, double to})> _breakNames(
  WeightData data, [
  double width = _width,
]) {
  final scene = data.scene(null);
  return _painter(data).breakNames(WeightBlend(scene, scene, 1, width: width));
}

BodyWeightEntry _weighed(int ago) =>
    BodyWeightEntry(date: DateTime(2026, 12, 22 - ago), kg: 76 + ago % 4 / 2);

List<BodyWeightEntry> _weekly(int from, int to) => [
  for (var ago = from; ago >= to; ago -= 7) _weighed(ago),
];

final _chart = find.byWidgetPredicate(
  (widget) => widget is CustomPaint && widget.painter is HistoryPainter,
);

HistoryPainter _shown(WidgetTester tester) =>
    tester.widget<CustomPaint>(_chart).painter! as HistoryPainter;

/// How long the shown time is just now.
double _days(WidgetTester tester) {
  final painter = _shown(tester);
  final axis = WeightBlend(
    painter.from,
    painter.to,
    painter.at.value,
    width: tester.getSize(_chart).width,
  ).axis;
  return axis.to - axis.from;
}

Future<void> _pump(WidgetTester tester, WeightData data, {bool calm = false}) =>
    pumpZ(
      tester,
      HistoryChart(data: data, selected: null, onSelected: (_) {}),
      calm: calm,
    );

void main() {
  setUpAll(loadZenithFonts);

  test('grows with the room it gets, and with the text', () {
    final data = _data(days(7), Timeframe.days7);

    expect(_painter(data).height, 148);
    expect(_painter(data, least: 300).height, 300);
    expect(_painter(data, scaler: const TextScaler.linear(2)).height, 148 + 16);
  });

  testWidgets('draws one, few and many entries, also on the way', (
    tester,
  ) async {
    for (final count in [1, 12, 500]) {
      final from = _data(days(count), Timeframe.days7);
      for (final at in [0.0, 0.3, 0.7, 1.0]) {
        await tester.pumpWidget(
          Center(
            child: CustomPaint(
              painter: _painter(_data(days(count)), from: from, at: at),
              size: const Size(_width, 148),
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: '$count at $at');
      }
    }
  });

  group('another timeframe', () {
    final weeks = _data(days(400, ago: 0), Timeframe.weeks4);
    final months = _data(days(400, ago: 0), Timeframe.months6);

    testWidgets('is a zoom without a jump', (tester) async {
      await _pump(tester, weeks);
      final start = _days(tester);
      await _pump(tester, months);
      expect(_days(tester), closeTo(start, 1e-6));

      var before = start;
      var frames = 0;
      while (tester.hasRunningAnimations) {
        await tester.pump(const Duration(milliseconds: 16));
        final now = _days(tester);
        expect(now / before, inInclusiveRange(1 - 1e-9, 1.12));
        before = now;
        frames++;
      }
      expect(frames, greaterThan(50));
      expect(before, greaterThan(150));
    });

    testWidgets('goes on from where the last zoom was cut short', (
      tester,
    ) async {
      await _pump(tester, weeks);
      await _pump(tester, months);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final halfway = _days(tester);
      expect(halfway, inExclusiveRange(30, 180));

      await _pump(tester, weeks);
      expect(_days(tester), closeTo(halfway, 1e-6));
      await tester.pumpAndSettle();
      expect(_days(tester), 27);
    });

    testWidgets('is there at once with reduced motion', (tester) async {
      await _pump(tester, weeks, calm: true);
      await _pump(tester, months, calm: true);

      expect(tester.hasRunningAnimations, isFalse);
      expect(_days(tester), greaterThan(150));
    });
  });

  testWidgets('a chosen point does not glide', (tester) async {
    final data = _data(days(20), Timeframe.weeks4);
    await _pump(tester, data);
    await pumpZ(
      tester,
      HistoryChart(data: data, selected: 3, onSelected: (_) {}),
    );

    expect(tester.hasRunningAnimations, isFalse);
    expect(_shown(tester).to.marker.$1, -18);
  });

  group('a long time without an entry', () {
    // Weekly, five months without, then weekly again.
    final points = [..._weekly(300, 230), ..._weekly(77, 0)];

    test('says how long it was, shorter where that does not fit', () {
      final name = _breakNames(_data(points)).single;
      expect(name.text, '5 months without an entry');
      expect(name.from, greaterThanOrEqualTo(0));
      expect(name.to, lessThanOrEqualTo(_width));

      expect(_breakNames(_data(points), 190).single.text, '5 months');
    });

    test('is one of several, whose names keep apart', () {
      final names = _breakNames(
        _data([
          for (final start in [2000, 1500, 1000, 500])
            ..._weekly(start, start - 14),
        ]),
      )..sort((a, b) => a.from.compareTo(b.from));

      expect(names, isNotEmpty);
      for (var i = 1; i < names.length; i++) {
        expect(names[i].from, greaterThan(names[i - 1].to));
      }
    });

    testWidgets('is drawn as a fold, and read to a screen reader', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final data = _data(points);
      final before = [
        for (var i = 0; i < data.points.length; i++)
          if (data.breakAfter(i) != null) i,
      ].single;
      await pumpZ(
        tester,
        HistoryChart(data: data, selected: before, onSelected: (_) {}),
      );

      expect(
        tester
            .getSemantics(
              find.bySemanticsLabel('Past weights, drag to look back'),
            )
            .value,
        endsWith(', then 5 months without an entry'),
      );
      expect(_chart, paints..path(color: ChartPalette.foldNightShade));
      semantics.dispose();
    });
  });

  test('its line and dots stand out on the dark card of both appearances', () {
    final data = _data(_weekly(200, 1));
    final scene = data.scene(null);
    for (final colors in [ZColors.light, ZColors.dark]) {
      final painter = HistoryPainter(
        from: scene,
        to: scene,
        at: const AlwaysStoppedAnimation(1),
        breaks: data.breaks,
        colors: colors,
        scaler: TextScaler.noScaling,
      );
      for (final ground in colors.night.colors) {
        expect(contrastOf(colors.onNight, ground), greaterThan(10));
        expect(contrastOf(colors.onNightSoft, ground), greaterThan(4.5));
        expect(contrastOf(colors.accent, ground), greaterThan(3));
      }
      expect(
        (Canvas canvas) => painter.paint(canvas, const Size(_width, 200)),
        paintsColour(colors.accent),
      );
    }
  });
}
