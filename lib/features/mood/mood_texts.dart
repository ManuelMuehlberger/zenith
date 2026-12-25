/// The headline of the hero, which changes with what is picked.
library;

import '../../domain/mood.dart';
import '../../domain/mood_changes.dart';
import '../../domain/mood_wording.dart';
import '../../domain/wording.dart';
import '../../ui/icons.dart';
import 'mood_view.dart';

typedef MoodHeadline = ({String title, String note});

/// The places of the entries that the picture lights up and the legend counts:
/// those of the pick, else all of the span.
List<int> pickedMoods(List<MoodEntry> all, MoodSpan span, MoodView view) {
  final pick = view.pick;
  if (pick == null) return span.entries;
  return [
    for (final place in span.entries)
      if (!all[place].day.isBefore(pick.from) &&
          !all[place].day.isAfter(pick.to))
        place,
  ];
}

MoodHeadline moodHeadline(List<MoodEntry> all, MoodSpan span, MoodView view) {
  if (view.only case final mood?) return _only(all, span, mood);
  if (view.pick case final pick?) {
    return _picked(all, span, pick, pickedMoods(all, span, view));
  }
  final head = moodHead(all, span);
  return (title: moodTitle(head, span.frame), note: moodNote(head, span.frame));
}

/// `41 × not great`, and when it was most frequent.
MoodHeadline _only(List<MoodEntry> all, MoodSpan span, int mood) {
  int count(Iterable<int> places) =>
      places.where((i) => all[i].mood == mood).length;
  MoodBin? most;
  var best = 0;
  for (final bin in span.bins) {
    final here = count(bin.entries);
    if (here >= best) {
      best = here;
      most = bin;
    }
  }
  var note = 'spread out';
  if (most != null && best > 1) {
    final name = moodBinName(most, span.unit, span.today);
    final week = span.unit == MoodUnit.week ? 'the week ' : '';
    note = 'most in $week$name';
  }
  return (
    title: '${count(span.entries)} × ${moodWord(mood).toLowerCase()}',
    note: note,
  );
}

MoodHeadline _picked(
  List<MoodEntry> all,
  MoodSpan span,
  MoodPick pick,
  List<int> places,
) {
  final change = pick.change;
  final bin = pick.bin;
  final title = change != null
      ? moodChangeTitle(change)
      : moodBinName(bin!, span.unit, span.today);
  if (places.length == 1) {
    final entry = all[places.single];
    return (
      title: title,
      note: '${entry.name}, ${moodWord(entry.mood).toLowerCase()}',
    );
  }
  final count = countText(places.length, 'workout');
  if (change != null) {
    final when = moodChangeText(change, span.unit, span.today);
    return (title: title, note: '$count, $when');
  }
  return (title: title, note: '$count${_against(span, bin!)}');
}

/// `, darker than October`
String _against(MoodSpan span, MoodBin bin) {
  final at = span.bins.indexWhere((b) => b.from == bin.from);
  if (at < 1) return '';
  final before = span.bins[at - 1];
  // Not [bin] itself: a mood may have changed since it was picked.
  final word = switch (moodTrend(span.bins[at].mean - before.mean)) {
    MoodTrend.brighter => 'brighter than',
    MoodTrend.darker => 'darker than',
    MoodTrend.steady => 'like',
  };
  return ', $word ${moodBefore(before, span.unit)}';
}
