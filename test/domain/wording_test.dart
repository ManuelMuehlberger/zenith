import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/periods.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/wording.dart';

import '../helpers/progress_fixtures.dart';

const kg = WeightUnit.kg;
const lb = WeightUnit.lb;

SetEntry set(int reps, [double weight = 0]) =>
    SetEntry.strength(reps: reps, kg: weight);

const exercise = ExerciseInfo(
  id: 'bench',
  name: 'Bench press',
  kind: ExerciseKind.strength,
  equipment: Equipment.barbell,
);

const treadmill = ExerciseInfo(
  id: 'treadmill',
  name: 'Treadmill',
  kind: ExerciseKind.cardio,
  equipment: Equipment.machine,
);

ExerciseChange change({
  double weight = 0,
  double previous = 0,
  int reps = 0,
  int seconds = 0,
  bool isFirstTime = false,
}) => ExerciseChange(
  exercise: const PastExercise(id: 'a', exercise: exercise, sets: []),
  sets: const [],
  kg: weight,
  previousKg: previous,
  reps: reps,
  seconds: seconds,
  isFirstTime: isFirstTime,
);

void main() {
  group('sets', () {
    test('every set the same', () {
      expect(setsText(List.filled(4, set(8, 62.5)), kg), '4 × 8, 62.5 kg');
    });

    test('reps differ', () {
      final sets = [set(8, 62.5), set(8, 62.5), set(8, 62.5), set(7, 62.5)];

      expect(setsText(sets, kg), '8, 8, 8, 7 reps, 62.5 kg');
    });

    test('weights differ', () {
      final sets = [set(8, 62.5), set(8, 60), set(8, 60), set(6, 55)];

      expect(setsText(sets, kg), '4 sets, up to 62.5 kg');
    });

    test('one set', () {
      expect(setsText([set(8, 40)], kg), '40 kg × 8');
      expect(setText(set(8, 40), kg), '40 kg × 8');
    });

    test('no weight', () {
      expect(setsText(List.filled(4, set(8)), kg), '4 × 8');
      expect(setsText([set(8), set(7)], kg), '8, 7 reps');
      expect(setsText([set(8)], kg), '8 reps');
      expect(setText(set(1), kg), '1 rep');
    });

    test('weight added to the body has a plus, 0 stays', () {
      const body = Equipment.bodyweight;
      expect(setText(set(8, 12.5), kg, equipment: body), '+12.5 kg × 8');
      expect(setText(set(8), kg, equipment: body), '8 reps');
      expect(
        setsText(List.filled(3, set(8, 12.5)), kg, equipment: body),
        '3 × 8, +12.5 kg',
      );
      expect(
        setsText([set(8, 12.5), set(8, 10)], kg, equipment: body),
        '2 sets, up to +12.5 kg',
      );
      expect(weightText(0, kg, equipment: body), '0 kg');
      expect(loadText(12.5, Equipment.barbell), '12.5');
    });

    test('no sets', () {
      expect(setsText(const [], kg), '');
    });

    test('cardio', () {
      const done = SetEntry.cardio(seconds: 624, level: 5);
      const planned = SetEntry.cardio(seconds: 600, level: 5);
      const noLevel = SetEntry.cardio(seconds: 624, level: 0);

      expect(setText(done, kg), '10:24, level 5');
      expect(setsText([done], kg), '10:24, level 5');
      expect(setText(planned, kg, planned: true), '10 min');
      expect(setsText([planned], kg, planned: true), '10 min');
      expect(setText(noLevel, kg), '10:24');
    });

    test('several cardio sets add up', () {
      const five = SetEntry.cardio(seconds: 300, level: 5);
      const six = SetEntry.cardio(seconds: 300, level: 6);

      expect(setsText([five, five], kg), '10:00, level 5');
      expect(setsText([five, six], kg), '10:00');
    });

    test('in lb', () {
      final sets = List.filled(3, set(5, 135 * 0.45359237));

      expect(setsText(sets, lb), '3 × 5, 135 lb');
      expect(setText(sets.first, lb), '135 lb × 5');
    });
  });

  group('weight', () {
    test('a weight as a number of the chosen unit', () {
      expect(weightIn(100, WeightUnit.kg), 100);
      expect(weightIn(45.359237, WeightUnit.lb), closeTo(100, 1e-9));
    });

    test('at most two decimals, no trailing zeros', () {
      expect(weightText(62.5, kg), '62.5 kg');
      expect(weightText(60, kg), '60 kg');
      expect(weightText(1.256, kg), '1.25 kg');
      expect(weightText(0, kg), '0 kg');
    });

    test('in lb', () {
      expect(weightText(137.5 * 0.45359237, lb), '137.5 lb');
      expect(weightText(62.5, lb), '138 lb');
      expect(weightText(60, lb), '132.5 lb');
    });

    test('without the unit in a column headed kg', () {
      expect(weightText(62.5, kg, withUnit: false), '62.5');
    });

    test('body weight always has one decimal', () {
      expect(bodyWeightText(78, kg), '78.0 kg');
      expect(bodyWeightText(78.44, kg), '78.4 kg');
      expect(bodyWeightText(78, lb), '172.0 lb');
      expect(bodyWeightText(78, kg, withUnit: false), '78.0');
    });
  });

  group('numbers', () {
    test('thousands', () {
      expect(numberText(3834), '3,834');
      expect(numberText(18340), '18,340');
      expect(numberText(1234567.5), '1,234,567.5');
      expect(numberText(999), '999');
      expect(weightText(3834, kg), '3,834 kg');
    });

    test('negative numbers have a real minus', () {
      expect(numberText(-2.5), '−2.5');
      expect(numberText(-0.001), '0');
    });

    test('half sets', () {
      expect(countText(12.5, 'set'), '12.5 sets');
      expect(countText(9.38, 'set'), '9.5 sets');
      expect(countText(30.25, 'set'), '30.5 sets');
    });

    test('singular', () {
      expect(countText(1, 'set'), '1 set');
      expect(countText(1, 'rep'), '1 rep');
      expect(countText(1, 'workout'), '1 workout');
      expect(countText(1, 'exercise'), '1 exercise');
      expect(countText(0, 'workout'), '0 workouts');
    });
  });

  group('days', () {
    final today = DateTime(2026, 12, 22, 9);

    test('today and yesterday', () {
      expect(dayText(DateTime(2026, 12, 22, 23), today), 'Today');
      expect(dayText(DateTime(2026, 12, 21, 23, 59), today), 'Yesterday');
    });

    test('earlier this year', () {
      expect(dayText(DateTime(2026, 12, 19), today), 'Sat 19 Dec');
    });

    test('the year only for past years', () {
      expect(dayText(DateTime(2025, 12, 19), today), '19 Dec 2025');
      expect(
        dayText(DateTime(2025, 12, 31), DateTime(2026, 1, 1)),
        'Yesterday',
      );
    });

    test('the day after the clocks changed', () {
      expect(
        dayText(DateTime(2026, 3, 29), DateTime(2026, 3, 30)),
        'Yesterday',
      );
    });
  });

  test('says when the last backup was saved', () {
    final today = DateTime(2026, 12, 22, 9);
    String text(DateTime? day) => lastBackupText(day, today);

    expect(text(null), 'Never saved');
    expect(text(DateTime(2026, 12, 22, 0, 1)), 'Last one today');
    expect(text(DateTime(2026, 12, 21, 23, 59)), 'Last one yesterday');
    expect(text(DateTime(2026, 12, 3)), 'Last one 3 December');
    expect(text(DateTime(2025, 12, 3)), 'Last one 3 December 2025');
  });

  group('durations', () {
    test('minutes and hours', () {
      expect(hoursText(48), '48 min');
      expect(hoursText(166), '2 h 46 min');
      expect(hoursText(120), '2 h');
    });

    test('clock', () {
      expect(clockText(const Duration(seconds: 72)), '1:12');
      expect(clockText(const Duration(seconds: 5)), '0:05');
      expect(clockText(const Duration(hours: 1, seconds: 9)), '1:00:09');
      expect(clockText(const Duration(seconds: -3)), '0:00');
    });
  });

  group('compared with usual', () {
    test('every verdict', () {
      expect(verdictText(UsualVerdict.more), 'More than usual');
      expect(verdictText(UsualVerdict.usual), 'Your usual amount');
      expect(verdictText(UsualVerdict.less), 'Less than usual');
    });

    test('too little data', () {
      expect(verdictText(UsualVerdict.noComparison), 'No comparison yet');
      expect(
        verdictText(UsualVerdict.noComparison, trained: false),
        'Not trained lately',
      );
      expect(notYetText, 'Not yet');
      expect(repeatFirstText, 'Repeat an exercise first');
    });

    test('helping muscles and the strength measure', () {
      expect(helpsText, 'Helps, counts half');
      expect(
        strengthMeasureText,
        'Max is what you could lift once, estimated from weight and reps',
      );
      expect(withBodyWeightText, 'Pull-ups and dips count your body weight');
    });
  });

  test('a change of reps', () {
    expect(repsChangeText(5), '+5 reps');
    expect(repsChangeText(-1), '−1 rep');
    expect(repsChangeText(0), 'Same');
  });

  group('a shown weight', () {
    test('is rounded to 0.5 lb and 0.25 kg', () {
      expect(shownWeight(60, lb), 132.5);
      expect(shownWeight(61.23496995, lb), 135);
      expect(shownWeight(1.25, kg), 1.25);
      expect(shownWeight(62.6, kg), 62.5);
      expect(shownWeight(62.65, kg), 62.75);
    });

    test('changes by the difference of what is shown', () {
      // 60 kg is shown as 132.5 lb and 62.5 kg as 138 lb.
      expect(shownWeightChange(60, 62.5, lb), 5.5);
      expect(changeText(change(weight: 2.5, previous: 60), lb), '+5.5 lb');
      expect(changeText(change(weight: -2.5, previous: 62.5), lb), '−5.5 lb');
      expect(changeText(change(weight: 0.05, previous: 60), kg), 'Same');
    });
  });

  test('an estimate is written in whole numbers of the unit', () {
    expect(wholeWeightText(75.999, WeightUnit.kg), '76 kg');
    expect(wholeWeightText(100, WeightUnit.lb), '220 lb');
  });

  group('a change between two estimates', () {
    test('is the difference of the two shown numbers', () {
      // 101.4 to 101.4 is nothing, though the estimate rose.
      expect(estimateChangeText(100.6, 101.4, WeightUnit.kg), 'Same');
      // 13 to 12 kg, never a percent.
      expect(estimateChangeText(12.6, 12.4, WeightUnit.kg), '−1 kg');
      expect(estimateChangeText(101.49, 101.5, WeightUnit.kg), '+1 kg');
      expect(estimateChangeText(101, 103, WeightUnit.kg), '+2 kg');
      expect(estimateChangeText(1000, 2100, WeightUnit.kg), '+1,100 kg');
    });

    test('is in the shown unit', () {
      // 222.7 lb and 224.4 lb are written 223 and 224.
      expect(estimateChangeText(101, 101.8, WeightUnit.lb), '+1 lb');
      // 221.1 and 221.4 lb are both written 221.
      expect(estimateChangeText(100.3, 100.4, WeightUnit.lb), 'Same');
      expect(estimateChangeText(103, 101, WeightUnit.lb), '−4 lb');
      expect(shownEstimate(101, WeightUnit.lb), 223);
    });

    test('is written like every other change', () {
      expect(shownChangeText(2.5, WeightUnit.kg), '+2.5 kg');
      expect(shownChangeText(-2.5, WeightUnit.lb), '−2.5 lb');
      expect(shownChangeText(0, WeightUnit.kg), 'Same');
    });
  });

  group('change', () {
    test('weight up and down', () {
      expect(changeText(change(weight: 2.5), kg), '+2.5 kg');
      expect(changeText(change(weight: -2.5), kg), '−2.5 kg');
      expect(changeText(change(weight: -5 * 0.45359237), lb), '−5 lb');
    });

    test('the weight wins over the reps', () {
      expect(changeText(change(weight: 2.5, reps: -3), kg), '+2.5 kg');
    });

    test('reps', () {
      expect(changeText(change(reps: 2), kg), '+2 reps');
      expect(changeText(change(reps: 1), kg), '+1 rep');
      expect(changeText(change(reps: -1), kg), '−1 rep');
    });

    test('cardio time', () {
      expect(changeText(change(seconds: 120), kg), '+2 min');
      expect(changeText(change(seconds: -60), kg), '−1 min');
      expect(changeText(change(seconds: 10), kg), 'Same');
    });

    test('same and first time', () {
      expect(changeText(change(), kg), 'Same');
      expect(changeText(change(isFirstTime: true), kg), 'First time');
    });
  });

  group('planned minutes', () {
    WorkoutPlan plan(List<PlannedExercise> exercises) => WorkoutPlan(
      id: 'p',
      name: 'Push day',
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
      exercises: exercises,
    );

    PlannedExercise planned(
      int sets, {
      ExerciseInfo info = exercise,
      SetEntry entry = const SetEntry.strength(reps: 8, kg: 60),
    }) => PlannedExercise(
      id: 'e',
      exercise: info,
      sets: List.filled(sets, entry),
      restSeconds: 120,
    );

    test('work, rest and changing, rounded to 5', () {
      // 13 sets of 3 min and 4 exercises of 3 min are 51 min.
      final push = plan([planned(4), planned(3), planned(3), planned(3)]);

      expect(plannedMinutes(push), 50);
    });

    test('cardio counts its planned time', () {
      final run = planned(
        1,
        info: treadmill,
        entry: const SetEntry.cardio(seconds: 1200, level: 5),
      );

      expect(plannedMinutes(plan([run])), 25);
    });

    test('nothing planned, and very little', () {
      expect(plannedMinutes(plan(const [])), 0);
      expect(plannedMinutes(plan([planned(0)])), 5);
    });
  });

  test('part of an exercise', () {
    expect(partSetsText(2, 3), '2 of 3 sets');
    expect(partSetsText(1, 1), '1 of 1 set');
  });

  test('a plan says its sets without weights', () {
    expect(planText(const []), '');
    const set = SetEntry.strength(reps: 8, kg: 60);
    expect(planText(const [set, set, set, set]), '4 × 8');
    expect(planText(const [set, SetEntry.strength(reps: 6, kg: 60)]), '2 sets');
    expect(
      planText(const [SetEntry.cardio(seconds: 1200, level: 3)]),
      '20 min',
    );
  });

  test('writes days and months, with the year for past years', () {
    final today = DateTime(2027, 1, 5);
    final past = DateTime(2026, 12, 2);
    expect(weekdayName(past), 'Wednesday');
    expect(monthName(past), 'December');
    expect(monthTitle(DateTime(2027), today), 'January');
    expect(monthTitle(past, today), 'December 2026');
    expect(dateText(today, today), '5 Jan');
    expect(dateText(past, today), '2 Dec 2026');
    expect(monthDayText(past, today), '2 December 2026');
    expect(calendarDayText(past, today), 'Wed 2 December 2026');
    expect(longDayText(DateTime(2027, 1, 4), today), 'Monday 4 January');
    expect(timeOfDayText(DateTime(2027, 1, 4, 7, 5)), '07:05');
  });

  test('writes a span of days within and across months and years', () {
    final today = DateTime(2026, 12, 22);
    String span(DateTime from, DateTime to) => dateSpanText(from, to, today);
    expect(span(DateTime(2026, 12, 7), DateTime(2026, 12, 13)), '7 to 13 Dec');
    expect(
      span(DateTime(2026, 11, 30), DateTime(2026, 12, 6)),
      '30 Nov to 6 Dec',
    );
    expect(
      span(DateTime(2025, 12, 3), DateTime(2025, 12, 9)),
      '3 to 9 Dec 2025',
    );
    expect(
      span(DateTime(2025, 12, 29), DateTime(2026, 1, 4)),
      '29 Dec 2025 to 4 Jan',
    );
  });

  test('never writes +0%', () {
    expect(percentText(null), 'Not yet');
    expect(percentText(0.3), 'Same');
    expect(percentText(-0.3), 'Same');
    expect(percentText(13.2), '+13%');
    expect(percentText(-4), '−4%');
  });

  test('names the month only for six months that start inside them', () {
    final today = DateTime(2026, 12, 22);
    final august = DateTime(2026, 8, 17);
    String span(Timeframe frame, DateTime? from) =>
        changeSpanText(frame, from, today);

    expect(span(Timeframe.days7, august), 'in 7 days');
    expect(span(Timeframe.weeks4, august), 'in 4 weeks');
    expect(span(Timeframe.months6, august), 'since August');
    expect(span(Timeframe.months6, DateTime(2025)), 'in 6 months');
    expect(span(Timeframe.months6, null), 'in 6 months');
    expect(span(Timeframe.all, DateTime(2025, 4, 2)), 'since 2025');
    expect(span(Timeframe.all, august), 'since August');
    expect(span(Timeframe.all, null), 'since the start');
  });

  test('writes the change of the body weight', () {
    String change(double kg, [WeightUnit unit = WeightUnit.kg]) =>
        weightChangeText(kg, unit, 'in 7 days');

    expect(change(0.3), '+0.3 kg in 7 days');
    expect(change(-1), '−1.0 kg in 7 days');
    expect(change(0.01), 'Same in 7 days');
    expect(change(1, WeightUnit.lb), '+2.2 lb in 7 days');
  });

  test('names a period of All', () {
    final may = DateTime(2026, 5, 4);

    expect(
      periodText(may, DateTime(2026, 5, 31), PeriodUnit.month),
      'May 2026',
    );
    expect(
      periodText(may, DateTime(2026, 6, 30), PeriodUnit.quarter),
      'May to Jun 2026',
    );
    expect(periodText(may, may, PeriodUnit.quarter), 'May 2026');
    expect(periodText(may, may, PeriodUnit.year), '2026');
    expect(sinceMonthText(DateTime(2025, 8, 30)), 'since Aug 2025');
  });

  test('names the year of a first time about a year ago', () {
    final today = DateTime(2026, 12, 22);
    String since(DateTime first) => timesSinceText(17, first, today);

    expect(since(DateTime(2026, 8, 19)), '17 times since August');
    expect(since(DateTime(2026, 2, 1)), '17 times since February');
    expect(since(DateTime(2026, 1, 31)), '17 times since January 2026');
    expect(since(DateTime(2025, 8, 1)), '17 times since August 2025');
    expect(
      timesSinceText(1, DateTime(2025, 12, 30), DateTime(2026, 1, 3)),
      '1 time since December',
    );
  });

  test('writes the best of a day by what the exercise is measured in', () {
    ProgressEntry entry(SetEntry set, double value) => ProgressEntry(
      sets: [set],
      best: set,
      value: value,
      change: ExerciseChange(
        exercise: PastExercise(id: 'e', exercise: bench, sets: [set]),
        sets: [set],
      ),
    );
    String say(ExerciseInfo info, ProgressMeasure measure, ProgressEntry e) =>
        progressText(
          ExerciseProgress(exercise: info, measure: measure, entries: [e]),
          e,
          WeightUnit.kg,
        );

    expect(
      say(
        bench,
        ProgressMeasure.weight,
        entry(const SetEntry.strength(reps: 8, kg: 60), 76),
      ),
      '60 kg × 8',
    );
    expect(
      say(
        pullUp,
        ProgressMeasure.weight,
        entry(const SetEntry.strength(reps: 6, kg: 5), 6),
      ),
      '+5 kg × 6',
    );
    expect(
      say(
        pullUp,
        ProgressMeasure.reps,
        entry(const SetEntry.strength(reps: 9, kg: 0), 12),
      ),
      '12 reps',
    );
    // Its level is not logged.
    expect(
      say(
        rower,
        ProgressMeasure.time,
        entry(const SetEntry.cardio(seconds: 624, level: 5), 624),
      ),
      '10:24',
    );
  });

  test('a great jump is written in percent', () {
    expect(jumpText(8.6), '+9% in 6 weeks');
  });

  test('a range of reps is named where an exercise climbs', () {
    expect(repsText(8, 12), '8 to 12');
    expect(repsText(8, null), '8');
    expect(repsText(8, 8), '8');
    expect(
      setsText([set(8, 80), set(8, 80)], kg, topReps: 12),
      '2 × 8 to 12, 80 kg',
    );
    expect(setsText([set(8, 80)], kg, topReps: 12), '80 kg × 8 to 12');
    expect(setsText([set(8)], kg, topReps: 12), '8 to 12 reps');
    expect(planText([set(8, 80), set(8, 80)], topReps: 12), '2 × 8 to 12');
  });

  test('the goal is the start weight and the planned reps, or the range', () {
    expect(goalText(set(11, 80), kg, reps: 8), '80 kg × 8');
    expect(goalText(set(11, 80), kg, reps: 8, top: 12), '8 to 12 reps');
    expect(goalText(set(11), kg, reps: 8), '8 reps');
  });

  test('short names of weekdays and months', () {
    expect(shortWeekdayName(DateTime(2026, 12, 20)), 'Sun');
    expect(shortMonthName(DateTime(2026, 12, 20)), 'Dec');
  });
}
