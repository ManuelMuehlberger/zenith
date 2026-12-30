import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_scope.dart';
import 'package:zenith/dev/sample_data.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/volume_focus.dart';
import 'package:zenith/features/home/deck_card.dart';
import 'package:zenith/features/home/home_deck.dart';
import 'package:zenith/features/home/home_page.dart';
import 'package:zenith/ui/card_art/next_set.dart';
import 'package:zenith/ui/surfaces.dart';
import 'package:zenith/features/home/insight_tiles.dart';
import 'package:zenith/features/home/home_data.dart';

import '../../helpers/gold.dart';
import '../scene.dart';

/// The pictures show the male figure, the sample profile has the female one.
Future<void> _male(WidgetTester tester) async {
  final stores = AppScope.of(tester.element(find.byType(HomePage)));
  final profile = stores.profile.profile!;
  await stores.profile.save(profile.copyWith(figure: FigureShape.male));
  await tester.pumpAndSettle();
}

/// Adds a Push day done today with [weights] per exercise, as planned else.
Future<void> _trained(
  WidgetTester tester, {
  required List<double> weights,
  required int minutes,
}) async {
  final stores = AppScope.of(tester.element(find.byType(HomePage)));
  final data = (stores.session as SampleSessionStore).data;
  final plan = data.plans.firstWhere((plan) => plan.id == 'push-day');
  data
    ..history.insert(
      0,
      PastWorkout(
        id: 'today',
        planId: plan.id,
        name: plan.name,
        style: plan.style,
        color: plan.color,
        startedAt: DateTime(2026, 12, 22, 17),
        minutes: minutes,
        exercises: [
          for (final (index, planned) in plan.exercises.indexed)
            PastExercise(
              id: planned.id,
              exercise: planned.exercise,
              sets: [
                for (final set in planned.sets)
                  SetEntry.strength(reps: set.reps, kg: weights[index]),
              ],
            ),
        ],
      ),
    )
    ..changed();
  await tester.pumpAndSettle();
}

Future<void> _calendar(WidgetTester tester) async {
  await _male(tester);
  final open = find.bySemanticsLabel(RegExp('Open the calendar'));
  await tester.ensureVisible(open);
  await tester.pumpAndSettle();
  await tester.tap(open);
  await tester.pumpAndSettle();
  // The pictures show the page from its top.
  tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .jumpTo(0);
}

Future<void> _afterWorkout(WidgetTester tester) async {
  await _male(tester);
  await _trained(tester, weights: [62.5, 40, 22, 10], minutes: 48);
}

Future<void> _afterFirst(WidgetTester tester) async {
  await _male(tester);
  await _trained(tester, weights: [40, 25, 12, 5], minutes: 52);
}

/// Replaces the history by one exercise on those days, to reach or nearly
/// reach one kind of medal.
Future<void> _history(
  WidgetTester tester,
  List<DateTime> days,
  double Function(int i) kg, {
  double? bodyWeight,
}) async {
  await _male(tester);
  final stores = AppScope.of(tester.element(find.byType(HomePage)));
  final data = (stores.session as SampleSessionStore).data;
  final base = data.exercises.firstWhere((e) => e.id == 'bench-press');
  data.bodyWeights.clear();
  if (bodyWeight != null) {
    data.bodyWeights.add(
      BodyWeightEntry(date: DateTime(2026, 12, 15), kg: bodyWeight),
    );
  }
  data
    ..history.clear()
    ..history.addAll([
      for (final (i, day) in days.indexed.toList().reversed)
        PastWorkout(
          id: 'medal-$i',
          name: 'Push day',
          style: CoverStyle.mosaic,
          color: CoverColor.orange,
          startedAt: day,
          minutes: 50,
          exercises: [
            PastExercise(
              id: 'medal-$i-bench',
              exercise: base,
              sets: [SetEntry.strength(reps: 8, kg: kg(i))],
            ),
          ],
        ),
    ])
    ..changed();
  await tester.pumpAndSettle();
}

/// Days [apart] up to the one [ago] days before today.
List<DateTime> _days(int count, {int ago = 3, int apart = 1}) => [
  for (var i = count - 1; i >= 0; i--) DateTime(2026, 12, 22 - ago - i * apart),
];

/// Three workouts in each of the last [weeks] weeks before this one.
List<DateTime> _weekDays(int weeks) => [
  for (var week = weeks - 1; week >= 0; week--)
    for (var day = 0; day < 3; day++) DateTime(2026, 12, 14 + day - week * 7),
];

Future<void> _newBest(WidgetTester tester) =>
    _history(tester, _days(2, ago: 0), (i) => 60 + i * 2.5);
Future<void> _newWorkouts(WidgetTester tester) =>
    _history(tester, _days(10, ago: 0), (_) => 1);
Future<void> _newWeeks(WidgetTester tester) => _history(tester, [
  ..._weekDays(2),
  DateTime(2026, 12, 21, 9),
  DateTime(2026, 12, 21, 18),
  DateTime(2026, 12, 22, 9),
], (_) => 1);
Future<void> _newBodyWeight(WidgetTester tester) =>
    _history(tester, _days(2, ago: 1), (i) => i == 0 ? 20 : 80, bodyWeight: 80);
Future<void> _newLifted(WidgetTester tester) =>
    _history(tester, _days(3), (_) => 450);
Future<void> _closeWorkouts(WidgetTester tester) =>
    _history(tester, _days(23), (_) => 1);
Future<void> _closeWeeks(WidgetTester tester) =>
    _history(tester, _weekDays(2), (_) => 1);
Future<void> _closeBodyWeight(WidgetTester tester) =>
    _history(tester, _days(1), (_) => 77.5, bodyWeight: 80);
Future<void> _closeLifted(WidgetTester tester) =>
    _history(tester, _days(3), (_) => 400);

/// One workout yesterday of [sets] per exercise, for one view of the body in
/// the Volume tile.
Future<void> _volume(
  WidgetTester tester,
  Map<String, int> sets, {
  bool male = true,
}) async {
  if (male) await _male(tester);
  final stores = AppScope.of(tester.element(find.byType(HomePage)));
  final data = (stores.session as SampleSessionStore).data;
  data
    ..history.clear()
    ..history.add(
      PastWorkout(
        id: 'view',
        name: 'Push day',
        style: CoverStyle.mosaic,
        color: CoverColor.orange,
        startedAt: DateTime(2026, 12, 21, 17),
        minutes: 50,
        exercises: [
          for (final MapEntry(key: id, value: count) in sets.entries)
            PastExercise(
              id: 'view-$id',
              exercise: data.exercises.firstWhere((e) => e.id == id),
              sets: [
                for (var i = 0; i < count; i++)
                  const SetEntry.strength(reps: 8, kg: 40),
              ],
            ),
        ],
      ),
    )
    ..changed();
  await tester.pumpAndSettle();
}

const _views = {
  'front': {'bench-press': 9, 'overhead-press': 4, 'incline-dumbbell': 3},
  'back': {'barbell-row': 9, 'lat-pulldown': 7, 'face-pull': 3},
  'legs': {'front-squat': 8, 'leg-press': 6},
  'legs-back': {'romanian-deadlift': 8, 'calf-raise': 6},
  'whole': {'bench-press': 6, 'front-squat': 6},
};

Future<void> _largeText(WidgetTester tester) async {
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await _volume(tester, _views['front']!);
}

/// The Volume tile alone takes the full width, as without a medal.
Widget _wide(VolumeView view, FigureShape shape) => ZPage(
  header: const SizedBox(),
  children: [
    InsightTiles(
      volume: HomeVolume(
        reps: 140,
        byMuscle: const {
          Muscle.chest: 90,
          Muscle.back: 60,
          Muscle.quads: 120,
          Muscle.hamstrings: 80,
          Muscle.glutes: 50,
          Muscle.calves: 30,
          Muscle.biceps: 20,
        },
        focus: (view: view, partReps: 140),
      ),
      shape: shape,
      onVolume: () {},
      onAward: () {},
    ),
  ],
);

final _volumeScenes = <Scene>[
  for (final MapEntry(key: view, value: sets) in _views.entries) ...[
    Scene('home-volume-$view', act: (tester) => _volume(tester, sets)),
    Scene(
      'home-volume-$view-female',
      act: (tester) => _volume(tester, sets, male: false),
    ),
  ],
  const Scene('home-volume-large-text', act: _largeText),
  for (final (view, shape) in const [
    (VolumeView.front, FigureShape.male),
    (VolumeView.legs, FigureShape.female),
  ])
    Scene(
      'home-volume-wide-${view.name}',
      page: () => _wide(view, shape),
      grows: false,
    ),
];

/// Changes the sample data below Home.
Future<void> _gold(
  WidgetTester tester,
  void Function(SampleData data) change,
) async {
  await _male(tester);
  final stores = AppScope.of(tester.element(find.byType(HomePage)));
  change((stores.session as SampleSessionStore).data);
  await tester.pumpAndSettle();
}

Future<void> _goldDay(WidgetTester tester) => _gold(tester, fiftyWorkouts);

Future<void> _goldCalendar(WidgetTester tester) async {
  await _goldDay(tester);
  await _calendar(tester);
  await tester.tap(find.bySemanticsLabel(RegExp('50 workouts')).first);
}

Future<void> _year(WidgetTester tester) => _gold(tester, yearToday);

CoverSpec _cover(CoverStyle style, CoverColor color, List<int> sets) =>
    CoverSpec(
      style: style,
      color: color,
      exercises: [
        for (final (i, count) in sets.indexed)
          CoverExercise(
            family: const [
              CoverFamily.chest,
              CoverFamily.shoulders,
              CoverFamily.back,
              CoverFamily.legs,
            ][i % 4],
            sets: count,
            firstReps: 8 + i,
          ),
      ],
    );

/// Every moment of a card, a line for each style in a colour of its own.
Widget _moments() {
  final now = DateTime(2026, 12, 22, 18);
  RestTimer rest(int left) => RestTimer(
    startedAt: now.subtract(Duration(seconds: 120 - left)),
    endsAt: now.add(Duration(seconds: left)),
  );
  final week = [
    _cover(CoverStyle.mosaic, CoverColor.orange, const [4, 3, 3, 3]),
    _cover(CoverStyle.horizon, CoverColor.peach, const [4, 3, 3]),
  ];
  const next = NextSet(family: CoverFamily.shoulders, done: 1, sets: 3);
  const rows = [
    (name: 'Bench press', amount: '4 × 8'),
    (name: 'Overhead press', amount: '3 × 8'),
    (name: 'Incline dumbbell press', amount: '3 × 10'),
  ];
  DeckWorkout card(
    CoverSpec cover,
    String name,
    String note, [
    DeckMoment? moment,
    DeckAction action = DeckAction.start,
  ]) => DeckWorkout(
    name: name,
    note: note,
    cover: cover,
    moment: moment,
    action: action,
    rows: action == DeckAction.past || action == DeckAction.week
        ? const []
        : rows,
    footer: 'and 1 more, about 50 min',
  );
  const press = 'Overhead press';
  const set = 'Set 2 of 3, 50 kg × 8';
  return Material(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final style in CoverStyle.values)
            for (final cover in [
              _cover(style, CoverColor.values[style.index % 5], const [
                4,
                3,
                3,
                3,
              ]),
            ])
              for (final workout in [
                card(cover, 'Push day', 'Chest and shoulders are rested'),
                card(
                  cover,
                  press,
                  set,
                  const NextSetMoment(next),
                  DeckAction.resume,
                ),
                for (final left in const [100, 30])
                  card(
                    cover,
                    press,
                    set,
                    NextSetMoment(next, rest: rest(left)),
                    DeckAction.resume,
                  ),
                card(
                  cover,
                  'Done for today',
                  'Push day, 13 sets in 52 min',
                  const DoneMoment(),
                  DeckAction.past,
                ),
                card(
                  cover,
                  'Push day',
                  'Start again, about 50 min',
                  const ReturnMoment(),
                ),
                card(
                  cover,
                  'Push day',
                  'One more makes 3 of 3 this week',
                  WeekMoment(week, open: true),
                ),
                card(
                  cover,
                  'Week complete',
                  '3 of 3 workouts',
                  WeekMoment([...week, cover]),
                  DeckAction.week,
                ),
              ])
                SizedBox(
                  width: 322,
                  height: 320,
                  child: DeckCard(
                    workout: workout,
                    now: () => now,
                    onOpen: () {},
                    onAction: () {},
                  ),
                ),
        ],
      ),
    ),
  );
}

/// Workouts on those days with the covers of the plans, newest last.
Future<void> _daysOf(
  WidgetTester tester,
  List<(DateTime, CoverStyle, CoverColor)> days, {
  int? goal,
}) async {
  await _male(tester);
  final stores = AppScope.of(tester.element(find.byType(HomePage)));
  if (goal != null) {
    await stores.profile.save(
      stores.profile.profile!.copyWith(weeklyGoal: goal),
    );
  }
  final data = (stores.session as SampleSessionStore).data;
  final base = data.history.first;
  data
    ..history.clear()
    ..history.addAll([
      for (final (i, (day, style, color)) in days.indexed.toList().reversed)
        PastWorkout(
          id: 'day-$i',
          name: 'Push day',
          style: style,
          color: color,
          startedAt: day,
          minutes: 52,
          exercises: base.exercises,
        ),
    ])
    ..changed();
  await tester.pumpAndSettle();
}

DateTime _at(int day, [int hour = 9]) => DateTime(2026, 12, day, hour);

Future<void> _oneToGo(WidgetTester tester) => _daysOf(tester, [
  (_at(21), CoverStyle.mosaic, CoverColor.orange),
  (_at(21, 18), CoverStyle.bloom, CoverColor.night),
]);
Future<void> _doneToday(WidgetTester tester) =>
    _daysOf(tester, [(_at(22), CoverStyle.thread, CoverColor.night)]);
Future<void> _weekComplete(WidgetTester tester) => _daysOf(tester, [
  (_at(21), CoverStyle.mosaic, CoverColor.orange),
  (_at(21, 18), CoverStyle.bloom, CoverColor.night),
  (_at(22), CoverStyle.braid, CoverColor.peach),
]);
Future<void> _break(WidgetTester tester) =>
    _daysOf(tester, [(_at(2), CoverStyle.thread, CoverColor.night)]);

/// Two days with two workouts, one of them today, and one with a single one.
Future<void> _twoADay(WidgetTester tester) => _daysOf(tester, [
  // Older months, so that the card opens to the calendar.
  (DateTime(2026, 10, 5, 9), CoverStyle.mosaic, CoverColor.orange),
  (_at(9, 7), CoverStyle.mosaic, CoverColor.orange),
  (_at(9, 18), CoverStyle.bloom, CoverColor.night),
  (_at(16), CoverStyle.horizon, CoverColor.peach),
  (_at(22, 7), CoverStyle.thread, CoverColor.night),
  (_at(22, 12), CoverStyle.braid, CoverColor.peach),
]);

Future<void> _twoCalendar(WidgetTester tester) async {
  await _twoADay(tester);
  await _calendar(tester);
}

Future<void> _twoSheet(WidgetTester tester) async {
  await _twoCalendar(tester);
  await tester.tap(find.bySemanticsLabel(RegExp('^Wednesday 9 December')));
  await tester.pumpAndSettle();
}

/// The rest of the running workout is over.
Future<void> _nextSet(WidgetTester tester) async {
  await _male(tester);
  final stores = AppScope.of(tester.element(find.byType(HomePage)));
  stores.session.skipRest();
  await tester.pumpAndSettle();
}

Future<void> _listed(WidgetTester tester) async {
  await _male(tester);
  await tester.tap(find.bySemanticsLabel('Show the exercises').first);
  await tester.pumpAndSettle();
}

/// Between the first card and the next one.
Future<void> _swiped(WidgetTester tester) async {
  await _male(tester);
  final deck = find.byKey(const PageStorageKey('home-deck'));
  tester
      .state<ScrollableState>(
        find.descendant(of: deck, matching: find.byType(Scrollable)),
      )
      .position
      .jumpTo(170);
  await tester.pump();
}

Future<void> _listedLarge(WidgetTester tester) async {
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await _listed(tester);
}

final _cardScenes = <Scene>[
  const Scene('home-cards', page: _moments, width: 2660),
  const Scene('home-card-one-to-go', act: _oneToGo),
  const Scene('home-card-done', act: _doneToday),
  const Scene('home-card-week', act: _weekComplete),
  const Scene('home-card-return', act: _break),
  const Scene(
    'home-card-next-set',
    variant: SampleVariant.running,
    act: _nextSet,
  ),
  const Scene('home-card-list', act: _listed),
  const Scene('home-card-list-large-text', act: _listedLarge, width: 360),
  const Scene('home-card-narrow', act: _male, width: 320),
  const Scene('home-card-swipe', act: _swiped, still: true),
];

/// The first card held.
Future<void> _held(WidgetTester tester) async {
  final card = tester.getTopLeft(find.byType(DeckCard).first);
  await tester.longPressAt(card + const Offset(60, 130));
  await tester.pumpAndSettle();
}

final homeScenes = <Scene>[
  const Scene('home--held', act: _held, grows: false),
  ..._cardScenes,
  ..._volumeScenes,
  Scene('home-gold-day', act: _goldDay),
  Scene('home-gold-calendar', act: _goldCalendar),
  Scene('home-gold-year', act: _year),
  Scene('home-new-best', act: _newBest),
  Scene('home-new-workouts', act: _newWorkouts),
  Scene('home-new-weeks', act: _newWeeks),
  Scene('home-new-body-weight', act: _newBodyWeight),
  Scene('home-new-lifted', act: _newLifted),
  Scene('home-close-workouts', act: _closeWorkouts),
  Scene('home-close-weeks', act: _closeWeeks),
  Scene('home-close-body-weight', act: _closeBodyWeight),
  Scene('home-close-lifted', act: _closeLifted),
  Scene('home', act: _male),
  Scene('home-two-a-day', act: _twoADay),
  Scene('home-two-calendar', act: _twoCalendar),
  Scene('home-two-sheet', act: _twoSheet, grows: false),
  Scene('home-calendar', act: _calendar),
  Scene('home-after-workout', act: _afterWorkout),
  Scene('home-after-first', variant: SampleVariant.firstDay, act: _afterFirst),
  Scene('home-first-day', variant: SampleVariant.firstDay),
  Scene('home-no-plan', variant: SampleVariant.empty),
  Scene('running-home', variant: SampleVariant.running, act: _male),
];
