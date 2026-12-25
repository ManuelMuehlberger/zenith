import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/later_writer.dart';
import '../../domain/muscle.dart';
import '../../domain/stores.dart';

/// Which muscles a tap on the figure chooses.
enum TapMode { main, help }

bool _sameDraft(OwnExerciseDraft a, OwnExerciseDraft b) =>
    a.name == b.name &&
    a.kind == b.kind &&
    a.main == b.main &&
    listEquals(a.helpers, b.helpers) &&
    a.equipment == b.equipment &&
    a.note == b.note &&
    a.imagePath == b.imagePath &&
    a.logsLevel == b.logsLevel;

/// The state of the form, with the rules of its taps and of its button. A new
/// exercise is stored by [save], changes of an existing one at once.
class OwnExerciseController extends ChangeNotifier {
  OwnExerciseController(
    this.store, {
    String name = '',
    this.editId,
    this.onWriteFailed,
  }) {
    final edited = editId == null ? null : store.byId(editId!);
    if (edited != null) _load(edited);
    nameField.text = _name = edited?.name ?? name;
    _note = noteField.text;
    if (edited != null) {
      _before = _stored = _draftAs(edited.name);
      _back = store.restorerOf(edited.id);
    }
    nameField.addListener(_onText);
    noteField.addListener(_onText);
  }

  final ExerciseStore store;
  final String? editId;
  VoidCallback? onWriteFailed;
  final nameField = TextEditingController();
  final noteField = TextEditingController();

  /// What the fields hold.
  var _name = '';
  var _note = '';

  /// The exercise when the page was opened and as it is stored by now, and how
  /// to get the first back. Null for a new one.
  OwnExerciseDraft? _before;
  OwnExerciseDraft? _stored;
  Undo? _back;
  var _wrote = false;
  var _disposed = false;
  late final LaterWriter<bool> _writer = LaterWriter(
    (_) => _write(),
    onFailed: () => onWriteFailed?.call(),
  );
  var _kind = ExerciseKind.strength;
  var _mode = TapMode.main;
  Muscle? _main;
  final _helpers = <Muscle>{};
  Equipment? _equipment;
  String? _imagePath;
  var _logsLevel = true;
  Muscle? _refused;
  var _saving = false;

  /// Whether an existing exercise is changed.
  bool get editing => _before != null;

  ExerciseKind get kind => _kind;
  TapMode get mode => _mode;
  Muscle? get main => _main;
  Equipment? get equipment => _equipment;
  String? get imagePath => _imagePath;
  bool get logsLevel => _logsLevel;
  bool get saving => _saving;

  /// In the order of the groups (WD2).
  List<Muscle> get helpers => [
    for (final muscle in Muscle.values)
      if (_helpers.contains(muscle)) muscle,
  ];

  /// The equipment of the kind. Cardio has a machine or nothing.
  List<Equipment> get choices => _kind == ExerciseKind.cardio
      ? const [Equipment.machine, Equipment.bodyweight]
      : Equipment.values;

  String get hint {
    if (_refused case final muscle?) {
      return '${muscle.label} is already the main muscle';
    }
    return _mode == TapMode.main
        ? 'Tap the main muscle'
        : 'Tap the muscles that help, they count half';
  }

  /// What is wrong with the name. The stored one stays free.
  String? get _nameProblem {
    final name = _name.trim();
    if (name.isEmpty) return 'Give it a name';
    if (name.toLowerCase() != _stored?.name.toLowerCase() &&
        store.isNameTaken(name)) {
      return 'This name is taken';
    }
    return null;
  }

  String? get _choiceMissing {
    if (_kind == ExerciseKind.cardio) return null;
    if (_main == null) return 'Choose a main muscle';
    return _equipment == null ? 'Choose the equipment' : null;
  }

  /// What is still missing, or null when the exercise can be saved.
  String? get missing => _nameProblem ?? _choiceMissing;

  void _load(ExerciseInfo exercise) {
    _kind = exercise.kind;
    _main = exercise.main;
    _helpers.addAll(exercise.helpers);
    _equipment = exercise.equipment;
    _imagePath = exercise.imagePath;
    _logsLevel = exercise.logsLevel;
    noteField.text = exercise.note;
  }

  set kind(ExerciseKind value) {
    _kind = value;
    if (!choices.contains(_equipment)) _equipment = null;
    _changed();
  }

  set mode(TapMode value) {
    _mode = value;
    _refused = null;
    notifyListeners();
  }

  set equipment(Equipment? value) {
    _equipment = value;
    _changed();
  }

  set imagePath(String? value) {
    _imagePath = value;
    _changed();
  }

  set logsLevel(bool value) {
    _logsLevel = value;
    _changed();
  }

  /// The first main muscle leads on to the helpers.
  void tapMuscle(Muscle muscle) {
    _refused = null;
    if (_mode == TapMode.main) {
      if (_main == null) _mode = TapMode.help;
      _main = muscle;
      _helpers.remove(muscle);
    } else if (muscle == _main) {
      _refused = muscle;
    } else if (!_helpers.remove(muscle)) {
      _helpers.add(muscle);
    }
    _changed();
  }

  void _onText() {
    final typed = nameField.text != _name || noteField.text != _note;
    _name = nameField.text;
    _note = noteField.text;
    typed ? _changed(gather: true) : notifyListeners();
  }

  void _changed({bool gather = false}) {
    notifyListeners();
    if (editing) _writer.put(true, gather: gather);
  }

  OwnExerciseDraft _draftAs(String name) {
    final cardio = _kind == ExerciseKind.cardio;
    return OwnExerciseDraft(
      name: name,
      kind: _kind,
      main: cardio ? null : _main,
      helpers: cardio ? const [] : helpers,
      equipment: _equipment,
      note: _note.trim(),
      imagePath: _imagePath,
      logsLevel: !cardio || _logsLevel,
    );
  }

  /// What can be stored of the form: an empty or taken name keeps the old one,
  /// and nothing while a muscle or the equipment is missing.
  OwnExerciseDraft? get _storable => _choiceMissing != null
      ? null
      : _draftAs(_nameProblem == null ? _name.trim() : _stored!.name);

  Future<void> _write() async {
    final draft = _storable;
    final previous = _stored!;
    if (draft == null || _sameDraft(draft, previous)) return;
    // The new name is not taken by the exercise itself.
    _stored = draft;
    try {
      await store.update(editId!, draft);
    } catch (_) {
      _stored = previous;
      rethrow;
    }
    _wrote = true;
    // A picked file has its own place now.
    final path = store.byId(editId!)?.imagePath;
    if (path == draft.imagePath) return;
    if (_imagePath == draft.imagePath) _imagePath = path;
    _stored = OwnExerciseDraft(
      name: draft.name,
      kind: draft.kind,
      main: draft.main,
      helpers: draft.helpers,
      equipment: draft.equipment,
      note: draft.note,
      imagePath: path,
      logsLevel: draft.logsLevel,
    );
    if (!_disposed) notifyListeners();
  }

  /// Writes what is not stored yet. False when that failed.
  Future<bool> flush() => _writer.flush();

  /// Called when the page is left. Null when the exercise is as it was.
  ({String name, Undo undo})? leave() {
    if (!editing) return null;
    final written = _writer.finish();
    final back = _back!;
    final now = _storable ?? _stored!;
    if (_sameDraft(now, _before!)) {
      // Steps there and back can have lost finer choices than the form shows.
      unawaited(
        written
            .then((_) => _wrote ? back() : null)
            .catchError((Object _) => onWriteFailed?.call()),
      );
      return null;
    }
    return (
      name: now.name,
      undo: () async {
        _writer.drop();
        await written;
        await back();
      },
    );
  }

  /// Creates the new exercise and returns its id. A second call while the first
  /// one runs returns null. Throws what the store throws.
  Future<String?> save() async {
    if (_saving || editing || missing != null) return null;
    _saving = true;
    try {
      return (await store.create(_draftAs(_name.trim()))).id;
    } catch (_) {
      _saving = false;
      rethrow;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    // Another try for a write that failed.
    if (editing) unawaited(flush());
    nameField.dispose();
    noteField.dispose();
    super.dispose();
  }
}
