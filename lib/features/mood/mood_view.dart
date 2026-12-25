import 'package:flutter/foundation.dart';

import '../../domain/mood.dart';
import '../../domain/mood_changes.dart';

/// Days picked on the page: a column, or a change from the list.
@immutable
class MoodPick {
  const MoodPick.column(MoodBin this.bin) : change = null;
  const MoodPick.change(MoodChange this.change) : bin = null;
  final MoodBin? bin;
  final MoodChange? change;

  DateTime get from => bin?.from ?? change!.from;
  DateTime get to => bin?.to ?? change!.to;
}

/// What the mood page shows: everything, some days, or one of the five moods.
class MoodView extends ChangeNotifier {
  MoodPick? _pick;
  int? _only;

  MoodPick? get pick => _pick;

  /// The mood that stands out, 1 to 5.
  int? get only => _only;

  bool get picked => _pick != null || _only != null;

  void choose(MoodPick? pick) {
    _pick = pick;
    _only = null;
    notifyListeners();
  }

  /// A second tap on a mood brings the others back.
  void toggle(int mood) {
    _only = _only == mood ? null : mood;
    _pick = null;
    notifyListeners();
  }

  void clear() => choose(null);

  /// A tap on the picture at [bin]. While something is picked, only another
  /// column is picked, anything else clears.
  void tap(MoodBin? bin) {
    if (bin == null) return clear();
    final same = _pick?.bin?.from == bin.from;
    choose(picked && (same || _only != null) ? null : MoodPick.column(bin));
  }
}
