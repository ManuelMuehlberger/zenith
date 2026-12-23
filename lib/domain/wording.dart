import 'insights.dart';
import 'plan.dart';
import 'profile.dart';

// Every formatted value on screen comes from here. F1 implements them,
// with the wording table of the design spec as test cases.

/// `62.5 kg`, or `137.5 lb`.
String weightText(double kg, WeightUnit unit, {bool withUnit = true}) =>
    throw UnimplementedError();

/// `4 × 8, 62.5 kg`, or `8, 8, 8, 7 reps, 62.5 kg`.
String setsText(List<SetEntry> sets, WeightUnit unit) =>
    throw UnimplementedError();

/// `40 kg × 8`, or `10:24, level 5`.
String setText(SetEntry set, WeightUnit unit) => throw UnimplementedError();

/// `Today`, `Yesterday`, `Sat 19 Dec`.
String dayText(DateTime day, DateTime today) => throw UnimplementedError();

/// `1:12`
String clockText(Duration duration) => throw UnimplementedError();

/// `2 h 46 min`
String hoursText(int minutes) => throw UnimplementedError();

/// `+2.5 kg`, `+1 rep`, `Same`, `First time`.
String changeText(ExerciseChange change, WeightUnit unit) =>
    throw UnimplementedError();

String verdictText(UsualVerdict verdict) => throw UnimplementedError();

/// `About 50 min`: 60 s work plus rest per set, 3 min per exercise, rounded to
/// 5 minutes.
int plannedMinutes(WorkoutPlan plan) => throw UnimplementedError();
