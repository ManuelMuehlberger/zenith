import 'wording.dart';

// A workout in which nothing happened for long was maybe not finished. The
// phone then shows a notification, and the app asks when it is opened. The
// phones work the time out again after a tap on the live card, with the same
// rules as here: `test/fixtures/live_taps.json` holds them to it.

/// So long nothing may happen before the question comes.
const quietLimit = Duration(minutes: 60);

/// A running cardio clock is training for this long.
const cardioAllowance = Duration(hours: 3);

/// Since when nothing happens, and whether the app asked about it already.
typedef QuietTime = ({DateTime since, bool asked});

/// The last logged set, else the start. A running cardio clock, started at
/// [clockSince], and "Keep going" at [keptAt] move it later.
DateTime quietSince({
  required DateTime startedAt,
  DateTime? lastLoggedAt,
  DateTime? clockSince,
  DateTime? keptAt,
}) {
  var since = lastLoggedAt ?? startedAt;
  for (final other in [?clockSince?.add(cardioAllowance), ?keptAt]) {
    if (other.isAfter(since)) since = other;
  }
  return since;
}

/// False as well when the clock of the phone was moved back.
bool isQuiet(DateTime since, DateTime now) =>
    now.difference(since) >= quietLimit;

/// The minutes of a workout that ends with its last set.
int minutesToLastSet(DateTime startedAt, DateTime lastLoggedAt) =>
    (lastLoggedAt.difference(startedAt).inSeconds / 60).ceil().clamp(1, 300);

/// `You logged the last set yesterday at 19:04.`
String lastSetSentence(DateTime? last, DateTime now) {
  if (last == null) return nothingLoggedText;
  final day = dayText(last, now);
  final when = switch (day) {
    'Today' => '',
    'Yesterday' => 'yesterday ',
    _ => 'on $day ',
  };
  return 'You logged the last set ${when}at ${timeOfDayText(last)}.';
}

const nothingLoggedText = 'Nothing logged yet.';

/// Where the phone puts the time of the last set.
const reminderTimeSlot = '{time}';

/// The notification, as the live card brings it to the phone.
class LiveReminder {
  const LiveReminder({required this.title, this.lastLoggedAt, this.keptAt});

  factory LiveReminder.of(
    String workoutName, {
    DateTime? lastLoggedAt,
    DateTime? keptAt,
  }) => LiveReminder(
    title: '$workoutName is still running',
    lastLoggedAt: lastLoggedAt,
    keptAt: keptAt,
  );

  final String title;
  final DateTime? lastLoggedAt;
  final DateTime? keptAt;

  Map<String, Object?> toJson() => {
    'title': title,
    'logged': 'Last set at $reminderTimeSlot. Finish it or keep going.',
    'none': nothingLoggedText,
    'last': lastLoggedAt?.millisecondsSinceEpoch,
    'kept': keptAt?.millisecondsSinceEpoch,
    'quiet': quietLimit.inMilliseconds,
    'cardio': cardioAllowance.inMilliseconds,
  };
}
