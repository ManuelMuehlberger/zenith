import '../../helpers/dark.dart';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/volume_focus.dart';
import 'package:zenith/features/home/volume_figure.dart';
import 'package:zenith/theme/zenith_theme.dart';
import 'package:zenith/ui/figure.dart';

const _picture = Key('picture');
const _tones = {
  Muscle.chest: MuscleTone.strong,
  Muscle.quads: MuscleTone.light,
};

Widget body(
  VolumeView view, {
  FigureShape shape = FigureShape.female,
  Map<Muscle, MuscleTone> tones = _tones,
  bool calm = false,
  bool seen = true,
  double width = 178,
  Brightness brightness = Brightness.light,
}) => MaterialApp(
  theme: zenithTheme(),
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: calm),
    child: TickerMode(
      enabled: seen,
      child: Center(
        child: RepaintBoundary(
          key: _picture,
          child: ColoredBox(
            color: const Color(0xFFFFFFFF),
            child: SizedBox(
              width: width,
              height: 144,
              child: inDark(
                VolumeFigure(view: view, shape: shape, tones: tones),
                dark: brightness == Brightness.dark,
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

/// The pixels of the picture as shown now.
Future<List<int>> pixels(WidgetTester tester) async {
  final render = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_picture),
  );
  late final List<int> bytes;
  await tester.runAsync(() async {
    final image = await render.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    bytes = data!.buffer.asUint8List();
    image.dispose();
  });
  return bytes;
}

/// What [view] looks like when nothing moves.
Future<List<int>> still(
  WidgetTester tester,
  VolumeView view, {
  FigureShape shape = FigureShape.female,
  double width = 178,
}) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(body(view, shape: shape, calm: true, width: width));
  return pixels(tester);
}

void main() {
  testWidgets('every view and both shapes look different', (tester) async {
    final seen = <String>{};
    for (final shape in FigureShape.values) {
      for (final view in VolumeView.values) {
        seen.add((await still(tester, view, shape: shape)).join(','));
        expect(tester.takeException(), isNull);
      }
    }
    expect(seen, hasLength(10));
  });

  testWidgets('a close view starts whole and glides there once', (
    tester,
  ) async {
    final whole = await still(tester, VolumeView.whole);
    final legs = await still(tester, VolumeView.legs);
    await tester.pumpWidget(const SizedBox());

    await tester.pumpWidget(body(VolumeView.legs));
    expect(listEquals(await pixels(tester), whole), isTrue);
    await tester.pump(const Duration(milliseconds: 400));
    final halfway = await pixels(tester);
    expect(listEquals(halfway, whole) || listEquals(halfway, legs), isFalse);
    await tester.pumpAndSettle();
    expect(listEquals(await pixels(tester), legs), isTrue);

    // The same again is no reason to move.
    await tester.pumpWidget(body(VolumeView.legs, tones: {..._tones}));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('it glides from the view it has to the next one', (tester) async {
    await tester.pumpWidget(body(VolumeView.whole));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(body(VolumeView.back));
    await tester.pumpAndSettle();
    final back = await pixels(tester);

    await tester.pumpWidget(body(VolumeView.legsBack));
    expect(listEquals(await pixels(tester), back), isTrue);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(listEquals(await pixels(tester), back), isFalse);

    // New sets alone blend their tones.
    await tester.pumpWidget(body(VolumeView.legsBack, tones: const {}));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('it waits while it cannot be seen', (tester) async {
    await tester.pumpWidget(body(VolumeView.front, seen: false));
    await tester.pump(const Duration(seconds: 2));
    final before = await pixels(tester);

    await tester.pumpWidget(body(VolumeView.front));
    expect(listEquals(await pixels(tester), before), isTrue);
    await tester.pumpAndSettle();
    expect(listEquals(await pixels(tester), before), isFalse);
  });

  testWidgets('with reduced motion the view is there at once', (tester) async {
    await tester.pumpWidget(body(VolumeView.front, calm: true));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pumpWidget(body(VolumeView.legs, calm: true));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a wide tile shows only one figure close', (tester) async {
    final wide = await still(tester, VolumeView.front, width: 366);

    // The first 60 columns stay the ground, nothing waits there.
    for (var row = 0; row < 144; row++) {
      final start = row * 366 * 4;
      expect(wide.sublist(start, start + 60 * 4), everyElement(255));
    }
  });

  testWidgets('it does not move again after being scrolled away', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: zenithTheme(),
        home: ListView(
          controller: scroll,
          children: const [
            SizedBox(
              height: 144,
              child: VolumeFigure(
                view: VolumeView.legs,
                shape: FigureShape.male,
                tones: _tones,
              ),
            ),
            SizedBox(height: 3000),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    scroll.jumpTo(2000);
    await tester.pump();
    scroll.jumpTo(0);
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('changes with the appearance without a glide', (tester) async {
    Widget shown(Brightness brightness) =>
        body(VolumeView.front, brightness: brightness);
    await tester.pumpWidget(shown(Brightness.dark));
    await tester.pumpAndSettle();
    final dark = await pixels(tester);

    await tester.pumpWidget(shown(Brightness.light));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(await pixels(tester), isNot(dark));

    await tester.pumpWidget(shown(Brightness.dark));
    await tester.pump();
    expect(await pixels(tester), dark);
  });
}
