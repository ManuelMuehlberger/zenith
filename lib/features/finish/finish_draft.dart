import 'package:material_ui/material_ui.dart';

import '../../domain/session.dart';
import '../../domain/stores.dart';

/// What was typed on the finish page. It outlives the page, so that going back
/// to the workout loses nothing. It is gone when the app is closed.
class FinishDraft {
  FinishDraft._(this.workoutId);

  static final _drafts = Expando<FinishDraft>();

  /// The draft of the running workout [workoutId].
  static FinishDraft of(SessionStore session, String workoutId) {
    final draft = _drafts[session];
    if (draft != null && draft.workoutId == workoutId) return draft;
    return _drafts[session] = FinishDraft._(workoutId);
  }

  final String workoutId;

  /// Null while the time from the start to now counts.
  final minutes = ValueNotifier<int?>(null);
  final mood = ValueNotifier<int?>(null);

  /// Null until the body weight sheet was saved.
  final bodyWeightKg = ValueNotifier<double?>(null);
  final note = TextEditingController();

  /// The changes to keep in the plan, by their key. None to start with.
  final kept = ValueNotifier<Set<String>>(const {});

  /// The changes that did not fit at first were opened.
  var allChanges = false;

  /// The note field was opened.
  var noting = false;

  /// The opening animation plays once.
  var opened = false;

  /// [shownMinutes] counts when the time was not changed.
  FinishDetails details(int shownMinutes) => FinishDetails(
    minutes: minutes.value ?? shownMinutes,
    mood: mood.value,
    note: note.text.trim(),
    bodyWeightKg: bodyWeightKg.value,
  );
}
