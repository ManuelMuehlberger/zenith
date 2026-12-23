// Renders every screen in light and dark mode to PNG, from a seeded temporary
// database. It is not a test: the file name keeps it out of `flutter test`.
//
//   flutter test test/visual/capture.dart
//
// Images go to build/screenshots, or to --dart-define=OUT=<directory>.
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/screens/advanced_insights_screen.dart';
import 'package:zenith/screens/create_workout_screen.dart';
import 'package:zenith/screens/custom_exercise_creator_screen.dart';
import 'package:zenith/screens/debug_settings_screen.dart';
import 'package:zenith/screens/edit_profile_screen.dart';
import 'package:zenith/screens/exercise_browser_screen.dart';
import 'package:zenith/screens/exercise_info_screen.dart';
import 'package:zenith/screens/exercise_picker_screen.dart';
import 'package:zenith/screens/main_screen.dart';
import 'package:zenith/screens/onboarding_screen.dart';
import 'package:zenith/screens/settings_screen.dart';
import 'package:zenith/screens/timeline_screen.dart';
import 'package:zenith/screens/workout_completion_screen.dart';
import 'package:zenith/screens/workout_detail_screen.dart';
import 'package:zenith/screens/workout_history_screen.dart';
import 'package:zenith/services/app_navigation_service.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/exercise_service.dart';
import 'package:zenith/services/workout_service.dart';
import 'package:zenith/services/workout_session_service.dart';
import 'package:zenith/services/workout_template_service.dart';
import 'package:zenith/theme/app_theme.dart';
import 'harness.dart';

const out = String.fromEnvironment('OUT', defaultValue: 'build/screenshots');

void main() {
  final key = GlobalKey();
  setUpAll(() async {
    Directory(out).createSync(recursive: true);
    await boot();
  });
  tearDownAll(() async {
    await DatabaseHelper().close();
    docs.deleteSync(recursive: true);
  });

  Future<void> shot(
    WidgetTester t,
    String name,
    Widget w,
    ThemeMode mode, {
    Future<void> Function()? then,
  }) async {
    final errors = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) =>
        errors.add(d.exceptionAsString().split('\n').first);
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3;
    t.view.padding = const FakeViewPadding(top: 141, bottom: 102);
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: withTestFonts(AppTheme.light),
          darkTheme: withTestFonts(AppTheme.dark),
          themeMode: mode,
          home: w,
        ),
      ),
    );
    await settle(t);
    if (then != null) {
      await then();
      await settle(t);
    }
    await t.runAsync(() async {
      final b =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 1.5);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      File(
        '$out/${name}_${mode.name}.png',
      ).writeAsBytesSync(data!.buffer.asUint8List());
    });
    FlutterError.onError = old;
    for (final e in errors.toSet()) {
      stdout.writeln('RENDER-ERROR $name ${mode.name}: $e');
    }
    await t.pumpWidget(const SizedBox());
    await settle(t, rounds: 12);
    t.view.reset();
  }

  Workout latest() =>
      (WorkoutService.instance.workouts
              .where((w) => w.status == WorkoutStatus.completed)
              .toList()
            ..sort((a, b) => b.startedAt!.compareTo(a.startedAt!)))
          .first;

  final screens =
      <String, (Widget Function(), Future<void> Function(WidgetTester)?)>{
        '01_home': (
          () {
            AppNavigationService.instance.goToTab(0);
            return const MainScreen();
          },
          null,
        ),
        '02_home_scrolled': (
          () {
            AppNavigationService.instance.goToTab(0);
            return const MainScreen();
          },
          (t) => t.drag(
            find.byType(CustomScrollView).first,
            const Offset(0, -520),
          ),
        ),
        '03_workouts': (
          () {
            AppNavigationService.instance.goToTab(1);
            return const MainScreen();
          },
          null,
        ),
        '04_insights': (
          () {
            AppNavigationService.instance.goToTab(2);
            return const MainScreen();
          },
          null,
        ),
        '05_insights_scrolled': (
          () {
            AppNavigationService.instance.goToTab(2);
            return const MainScreen();
          },
          (t) =>
              t.drag(find.byType(CustomScrollView).last, const Offset(0, -900)),
        ),
        '06_advanced_insights': (() => const AdvancedInsightsScreen(), null),
        '07_history': (() => const WorkoutHistoryScreen(), null),
        '08_workout_detail': (
          () => WorkoutDetailScreen(workout: latest()),
          null,
        ),
        '10_completion': (
          () => WorkoutCompletionScreen(session: latest()),
          null,
        ),
        '11_create_workout': (() => const CreateWorkoutScreen(), null),
        '12_exercise_picker': (
          () => const ExercisePickerScreen(multiSelect: true),
          null,
        ),
        '13_exercise_browser': (() => const ExerciseBrowserScreen(), null),
        '14_exercise_info': (
          () => ExerciseInfoScreen(
            exercise: ExerciseService.instance.exercises.firstWhere(
              (e) => latest().exercises.any((x) => x.exerciseSlug == e.slug),
              orElse: () => ExerciseService.instance.exercises.first,
            ),
          ),
          null,
        ),
        '15_custom_exercise': (() => const CustomExerciseCreatorScreen(), null),
        '16_settings': (() => const SettingsScreen(), null),
        '17_edit_profile': (() => const EditProfileScreen(), null),
        '18_debug': (() => const DebugSettingsScreen(), null),
        '19_dev_timeline': (() => const TimelineScreen(), null),
        '20_onboarding': (() => const OnboardingScreen(), null),
      };
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    screens.forEach((name, s) {
      testWidgets('$name ${mode.name}', (t) async {
        await shot(
          t,
          name,
          s.$1(),
          mode,
          then: s.$2 == null ? null : () => s.$2!(t),
        );
      });
    });
  }
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('edit + active ${mode.name}', (t) async {
      late Workout session;
      final tpl = (await t.runAsync(
        () => WorkoutTemplateService.instance.getAllWorkoutTemplates(),
      ))!.first;
      await shot(
        t,
        '21_edit_workout',
        CreateWorkoutScreen(workoutTemplate: tpl),
        mode,
      );
      await t.runAsync(() async {
        final ex = await WorkoutTemplateService.instance.getTemplateExercises(
          tpl.id,
        );
        session = await WorkoutSessionService.instance.startWorkout(
          Workout(
            id: tpl.id,
            name: tpl.name,
            exercises: ex,
            colorValue: tpl.colorValue,
            iconCodePoint: tpl.iconCodePoint,
          ),
        );
        final e = session.exercises.first;
        await WorkoutSessionService.instance.updateSet(
          e.id,
          e.sets.first.id,
          actualReps: 8,
          actualWeight: 60,
          isCompleted: true,
        );
      });
      AppNavigationService.instance.goToTab(1);
      await shot(t, '09_active_workout', const MainScreen(), mode);
      await t.runAsync(
        () => WorkoutSessionService.instance.clearActiveSession(
          deleteFromDb: true,
        ),
      );
    });
  }
}
