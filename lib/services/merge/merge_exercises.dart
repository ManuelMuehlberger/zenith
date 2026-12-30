import 'merge_rows.dart';

/// Which exercise of the phone each one of a backup is, and which ones the
/// phone lacks. An own one is the same if name and kind are the same, and also
/// if it was renamed since: sets of reps would not show under a cardio exercise.
// policy: allow-public-api a part of adding a backup.
class ExerciseMerge {
  /// [entries] are the exercises in the workouts and plans of the backup.
  ExerciseMerge(this._phone, List<Row> backup, {required List<Row> entries}) {
    _shared = {
      for (final entry in entries)
        if (_phone.byId('WorkoutExercise', entry['id']) case final here?
            when here['exerciseSlug'] == entry['exerciseSlug'])
          entry['exerciseSlug'],
    };
    _own = [
      for (final row in _phone['Exercise'])
        if (_isOwn(row)) row,
    ]..sort((a, b) => _archived(a).compareTo(_archived(b)));
    final inBackup = {for (final row in backup) row['slug']};
    for (final row in backup) {
      final slug = row['slug']! as String;
      final here = _onPhone(row);
      if (here != null) {
        _slugs[slug] = here;
        continue;
      }
      final free = _freeSlug(row, inBackup);
      _slugs[slug] = free;
      _missing[slug] = {...row, 'slug': free};
      // A deleted one and one of an earlier catalog only come with a workout
      // that needs them.
      if (_isOwn(row) && _archived(row) == 0 && !_isOtherKind(row)) {
        _wanted.add(slug);
      }
    }
  }

  final PhoneRows _phone;
  late final List<Row> _own;

  /// The slugs that name the same exercise on both sides, whatever it is called
  /// now: one and the same entry has it in both. The slug alone does not say
  /// that. It is made from the first name without other letters than a to z, so
  /// two phones can give the same one to different exercises.
  late final Set<Object?> _shared;
  final _slugs = <String, String>{};
  final _missing = <String, Row>{};
  final _wanted = <String>{};
  final _given = <String>{};

  /// Slugs that the backup itself has no exercise for.
  final unknown = <String>{};

  static bool _isOwn(Row row) => row['isCustom'] == 1;
  static int _archived(Row row) => row['isArchived'] == 1 ? 1 : 0;

  static bool _alike(Row a, Row b) =>
      textKey(a['name']) == textKey(b['name']) && a['type'] == b['type'];

  Row? _here(Object? slug) => _phone.byId('Exercise', slug);

  /// By an exercise, or by the switch of one that is gone.
  bool _isTaken(String slug) =>
      _here(slug) != null || _phone.byId('GymMachine', slug) != null;

  /// The one of the phone was made a cardio exercise since, or the other way.
  bool _isOtherKind(Row row) {
    final here = _here(row['slug']);
    return here != null &&
        (_shared.contains(row['slug']) ||
            textKey(here['name']) == textKey(row['name']));
  }

  String? _onPhone(Row row) {
    final here = _here(row['slug']);
    if (here != null) {
      final isBundled = !_isOwn(here) && !_isOwn(row);
      final isRenamed =
          _isOwn(here) &&
          _isOwn(row) &&
          here['type'] == row['type'] &&
          _shared.contains(row['slug']);
      if (isBundled || isRenamed || _alike(here, row)) {
        return here['slug']! as String;
      }
    }
    if (_isOwn(row)) {
      final named = _own.where((own) => _alike(own, row)).firstOrNull;
      if (named != null) return named['slug']! as String;
    }
    final brought = _here(_otherSlug(row, row['slug']! as String));
    return brought != null && _alike(brought, row)
        ? brought['slug']! as String
        : null;
  }

  static String _otherSlug(Row row, String slug) {
    final key = otherId('$slug/${textKey(row['name'])}/${row['type']}');
    return '${row['slug']}-${key.substring(0, 8)}';
  }

  String _freeSlug(Row row, Set<Object?> inBackup) {
    final own = row['slug']! as String;
    var free = own;
    while (_isTaken(free) ||
        _given.contains(free) ||
        (free != own && inBackup.contains(free))) {
      free = _otherSlug(row, free);
    }
    _given.add(free);
    return free;
  }

  /// The slug on the phone for [slug] of the backup, without adding anything.
  String peek(String slug) => _slugs[slug] ?? slug;

  /// The slug for a row that is added. Its exercise comes along if the phone
  /// lacks it.
  String use(String slug) {
    if (_missing.containsKey(slug)) _wanted.add(slug);
    if (!_slugs.containsKey(slug)) unknown.add(slug);
    return peek(slug);
  }

  /// The exercises to add, once all [use] is done.
  List<Row> get added => [
    for (final MapEntry(key: slug, value: row) in _missing.entries)
      if (_wanted.contains(slug)) row,
  ];

  /// Each of [added], as the backup and as the phone name it.
  Iterable<({String inBackup, String onPhone})> get addedSlugs => [
    for (final MapEntry(key: slug, value: row) in _missing.entries)
      if (_wanted.contains(slug))
        (inBackup: slug, onPhone: row['slug']! as String),
  ];

  /// How many of [added] the person will find among the own ones.
  int get ownCount =>
      added.where((row) => _isOwn(row) && _archived(row) == 0).length;
}
