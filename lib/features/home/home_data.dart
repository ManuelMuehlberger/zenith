import 'package:material_ui/material_ui.dart';

import '../../domain/calendar.dart';
import '../../domain/history.dart';
import '../../domain/insights.dart';
import '../../domain/muscle.dart';
import '../../domain/stores.dart';
import '../../domain/time_away.dart';
import '../../domain/volume_focus.dart';
import '../../domain/wording.dart';
import '../../ui/awards.dart';
import '../../ui/medals.dart';
import 'home_deck.dart';
import 'home_words.dart';

/// After this long without a new medal the next one takes the tile.
const _restDays = 21;

/// How long the day of every 50th workout stays gold.
const _goldDays = 7;

/// The medal tile: the medal reached last, or after a while the next one.
class HomeAward {
  const HomeAward({
    required this.heading,
    required this.title,
    required this.subtitle,
    this.look,
    this.open,
  });

  /// `New best`, `New medal`, `Latest medal`, `Next medal`.
  final String heading;
  final String title;
  final String subtitle;

  /// Of a reached medal.
  final MedalLook? look;

  /// The medal still to come, drawn as a ring.
  final Award? open;

  /// What the whole tile says to screen readers.
  String get label => '$heading, $title, $subtitle. Open achievements';
}

/// The day of every 50th workout while it is gold.
class GoldDay {
  const GoldDay({required this.day, required this.number, this.look});
  final DateTime day;
  final int number;

  /// Its medal. Not every 50 has one.
  final MedalLook? look;

  /// `50 workouts`
  String get title => countText(number, 'workout');
}

/// The reps of the last 7 days.
class HomeVolume {
  const HomeVolume({
    required this.reps,
    required this.byMuscle,
    this.focus = wholeBody,
  });
  final double reps;
  final Map<Muscle, double> byMuscle;

  /// How close the tile looks, and at what.
  final VolumeFocus focus;

  bool get _isWhole => focus.view == VolumeView.whole;
  bool get _isLegs =>
      focus.view == VolumeView.legs || focus.view == VolumeView.legsBack;

  /// `312 reps`, in a close view those of the part shown.
  String get title => repsCountText(_isWhole ? reps : focus.partReps);

  /// `last 7 days`, `upper body, 7 days`
  String get subtitle =>
      _isWhole ? 'last 7 days' : '${_isLegs ? 'legs' : 'upper body'}, 7 days';

  /// What the whole tile says to screen readers.
  String get label {
    final part = _isWhole ? '' : ' for ${_isLegs ? 'legs' : 'the upper body'}';
    return 'Volume, $title$part in the last 7 days';
  }

  /// `Chest 56 reps, Back 88 reps` (FG4).
  String get muscleText => [
    for (final muscle in Muscle.values)
      if ((byMuscle[muscle] ?? 0) > 0)
        '${muscle.label} ${repsCountText(byMuscle[muscle]!)}',
  ].join(', ');
}

/// Everything Home shows, read once after the stores changed.
class HomeData {
  HomeData._({
    required this.today,
    required this.firstName,
    required this.weekText,
    required this.figure,
    required this.hasPlans,
    required this.deck,
    required this.history,
    this.volume,
    this.award,
    this.year,
    this.goldDay,
    this.away,
  });

  factory HomeData.read(AppStores stores) {
    final now = stores.now();
    final today = DateTime(now.year, now.month, now.day);
    final profile = stores.profile.profile;
    final history = stores.history.workouts;
    final insights = stores.insights;
    final goal = countText(profile?.weeklyGoal ?? 3, 'workout');
    final moments = insights.goldMoments();
    final year = _year(moments, today);
    // A running workout ends the break, a finished one is in the history.
    final away = stores.session.current == null
        ? daysAway(history.firstOrNull?.startedAt, today)
        : null;
    return HomeData._(
      today: today,
      firstName: (profile?.name ?? '').trim().split(RegExp(r'\s+')).first,
      weekText: year != null
          ? _yearText(year, history.length)
          : away != null
          ? lastWorkedOutText(away)
          : '${insights.doneThisWeek} of $goal this week',
      year: year,
      away: away,
      // At most one gold thing on a screen, and the year comes first.
      goldDay: year == null ? _goldDay(stores, moments, today) : null,
      figure: profile?.figure ?? FigureShape.female,
      hasPlans: stores.plans.plans.isNotEmpty,
      deck: readDeck(stores, today),
      history: history,
      volume: history.isEmpty
          ? null
          : _volume(insights, volumeFocus(history, today)),
      award: history.isEmpty
          ? null
          : medalTile(AchievementData.read(stores), today),
    );
  }

  final DateTime today;
  final String firstName;
  final String weekText;
  final FigureShape figure;
  final bool hasPlans;
  final List<DeckWorkout> deck;

  /// Newest first.
  final List<PastWorkout> history;
  final HomeVolume? volume;
  final HomeAward? award;

  /// Set on the day a full year since the first workout is over.
  final int? year;
  final GoldDay? goldDay;

  /// Set when this is the return from a break.
  final int? away;

  String get greeting {
    final hello = away == null ? 'Hey' : 'Welcome back';
    return firstName.isEmpty ? hello : '$hello, $firstName';
  }

  String get initial =>
      firstName.isEmpty ? '' : firstName.characters.first.toUpperCase();

  /// Until there is something older than this month, one month is enough.
  bool get hasOlderMonths =>
      history.isNotEmpty &&
      history.last.startedAt.isBefore(DateTime(today.year, today.month));
}

int? _year(List<GoldMoment> moments, DateTime today) => moments
    .where((m) => m.kind == GoldKind.years && daysBetween(m.day, today) == 0)
    .firstOrNull
    ?.number;

String _yearText(int year, int workouts) {
  final years = year == 1 ? 'One year' : '$year years';
  return '$years today, ${countText(workouts, 'workout')}';
}

/// The newest 50th workout, for a week. A day that was also a full year stays
/// as all others.
GoldDay? _goldDay(AppStores stores, List<GoldMoment> moments, DateTime today) {
  final moment = moments.where((m) => m.kind == GoldKind.workouts).lastOrNull;
  if (moment == null || daysBetween(moment.day, today) >= _goldDays) {
    return null;
  }
  final isYear = moments.any(
    (m) => m.kind == GoldKind.years && m.day == moment.day,
  );
  if (isYear) return null;
  final medal = AchievementData.read(stores)
      .reached(AwardKind.workouts)
      .where((award) => award.value == '${moment.number}')
      .firstOrNull;
  return GoldDay(day: moment.day, number: moment.number!, look: medal?.look);
}

HomeVolume _volume(InsightsReader insights, VolumeFocus focus) {
  final report = insights.volume(Timeframe.days7);
  return HomeVolume(
    focus: focus,
    reps: report.total.value,
    byMuscle: {
      for (final MapEntry(:key, :value) in report.byMuscle.entries)
        key: value.value,
    },
  );
}

/// The medal reached last, after [_restDays] the next one. Never both.
// policy: allow-public-api tested with medals that no history leads to.
HomeAward? medalTile(AchievementData data, DateTime today) {
  final newest = data.newest;
  if (newest == null) return null;
  final age = daysBetween(newest.day!, today);
  final next = age < _restDays ? null : _closest(data);
  if (next != null) return next;
  return _reached(newest, today, isNew: age <= 1);
}

HomeAward _reached(Award award, DateTime today, {required bool isNew}) {
  final about = award.about;
  final (title, subtitle) = switch (award.kind) {
    AwardKind.record || AwardKind.bodyWeight => (award.title, award.line),
    AwardKind.weeks => ('${award.value} weeks', 'in a row'),
    AwardKind.lifted => (award.title, midSentence(about)),
    // The first workout has nothing to count from.
    AwardKind.workouts => (
      award.title,
      about.isEmpty ? dayText(award.day!, today) : midSentence(about),
    ),
  };
  final fresh = award.kind == AwardKind.record ? 'New best' : 'New medal';
  return HomeAward(
    heading: isNew ? fresh : 'Latest medal',
    title: title,
    subtitle: subtitle,
    look: award.look,
  );
}

/// The open medal that is furthest along.
HomeAward? _closest(AchievementData data) {
  final open = [
    for (final kind in AwardKind.values)
      if (data.next(kind) case final award? when award.toGo.isNotEmpty) award,
  ];
  if (open.isEmpty) return null;
  final award = open.reduce((a, b) => b.progress > a.progress ? b : a);
  return HomeAward(
    heading: 'Next medal',
    title: award.title,
    subtitle: award.toGo,
    open: award,
  );
}
