// Renders the scenes of the new app 390 wide at double resolution and full
// height, and compares them with the reference pictures. It is not a test: the
// file name keeps it out of `flutter test`.
//
//   flutter test test/visual/redesign.dart
//   flutter test test/visual/redesign.dart --dart-define=ONLY=home,plan
//   flutter test test/visual/redesign.dart --dart-define=DARK=true
//
// Then open build/redesign/compare.html. The dark pictures are in
// build/redesign-dark.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/zenith_app.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/appearance.dart';
import 'package:zenith/ui/medals.dart';

import '../helpers/medals.dart';
import '../helpers/redesign_checks.dart';
import 'compare_page.dart';
import 'scene.dart';
import 'scenes/achievements.dart';
import 'scenes/body_weight.dart';
import 'scenes/exercises.dart';
import 'scenes/finish.dart';
import 'scenes/first_start.dart';
import 'scenes/history.dart';
import 'scenes/home.dart';
import 'scenes/insights.dart';
import 'scenes/own_exercise.dart';
import 'scenes/plan.dart';
import 'scenes/profile.dart';
import 'scenes/progress.dart';
import 'scenes/rings.dart';
import 'scenes/running.dart';
import 'scenes/shell.dart';
import 'scenes/strength.dart';
import 'scenes/volume.dart';
import 'scenes/weight.dart';
import 'scenes/weight_lifted.dart';
import 'scenes/workouts.dart';

final _only = const String.fromEnvironment(
  'ONLY',
).split(',').where((name) => name.isNotEmpty).toSet();
const _dark = bool.fromEnvironment('DARK');

final _features = <String, List<Scene>>{
  'achievements': achievementsScenes,
  'body_weight': bodyWeightScenes,
  'exercises': exercisesScenes,
  'finish': finishScenes,
  'first_start': firstStartScenes,
  'history': historyScenes,
  'home': homeScenes,
  'insights': insightsScenes,
  'own_exercise': ownExerciseScenes,
  'plan': planScenes,
  'profile': profileScenes,
  'progress': progressScenes,
  'rings': ringsScenes,
  'running': runningScenes,
  'shell': shellScenes,
  'strength': strengthScenes,
  'volume': volumeScenes,
  'weight': weightScenes,
  'weight_lifted': weightLiftedScenes,
  'workouts': workoutsScenes,
};

final _out = Directory(_dark ? 'build/redesign-dark' : 'build/redesign');
final _now = DateTime(2026, 12, 22, 18);

/// Renders [scene] and returns it as a PNG, as high as its content.
Future<List<int>> _render(WidgetTester tester, Scene scene) async {
  final boundary = GlobalKey();
  var height = referenceSize.height;
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = Size(scene.width, height) * 2;
  addTearDown(tester.view.reset);
  // A standing clock: every run draws the same picture.
  final stores = SampleStores(variant: scene.variant, now: () => _now);
  if (_dark) await stores.phone!.chooseAppearance(Appearance.dark);
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: ZenithApp(stores: stores, home: scene.page?.call()),
    ),
  );
  await tester.pumpAndSettle();
  await scene.act?.call(tester);
  if (!scene.still) await tester.pumpAndSettle();
  // Lists only estimate their length, so grow until nothing scrolls.
  for (var round = 0; scene.grows && !scene.still && round < 5; round++) {
    final hidden = _hiddenHeight(tester);
    if (hidden < 1) break;
    height += hidden.ceilToDouble();
    tester.view.physicalSize = Size(scene.width, height) * 2;
    await tester.pumpAndSettle();
  }
  if (find.byType(Medal).evaluate().isNotEmpty) await drawMedals(tester);
  late final List<int> png;
  await tester.runAsync(() async {
    final render =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    png = data!.buffer.asUint8List();
  });
  return png;
}

/// How far the longest vertical list on screen can still scroll.
double _hiddenHeight(WidgetTester tester) {
  var hidden = 0.0;
  for (final state in tester.stateList<ScrollableState>(
    find.byType(Scrollable),
  )) {
    final position = state.position;
    if (position.axis != Axis.vertical || !position.hasContentDimensions) {
      continue;
    }
    final rest = position.maxScrollExtent - position.pixels;
    if (rest > hidden) hidden = rest;
  }
  return hidden;
}

void main() {
  final unknown = _only.difference(_features.keys.toSet());
  if (unknown.isNotEmpty) {
    throw ArgumentError.value(unknown, 'ONLY', 'Use some of ${_features.keys}');
  }
  setUpAll(() async {
    await loadZenithFonts();
    _out.createSync(recursive: true);
  });
  tearDownAll(
    () => writeComparePage(_out, references: Directory('docs/design/screens')),
  );

  for (final MapEntry(key: feature, value: scenes) in _features.entries) {
    if (_only.isNotEmpty && !_only.contains(feature)) continue;
    for (final scene in scenes) {
      testWidgets('$feature: ${scene.name}', (tester) async {
        // Tests paint shadows as solid blocks unless told not to.
        debugDisableShadows = false;
        try {
          final png = await _render(tester, scene);
          File('${_out.path}/${scene.name}.png').writeAsBytesSync(png);
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }
}
