import 'dart:convert';

import '../merge/merge_rows.dart';
import 'part_key.dart';
import 'phone_parts.dart';
import 'sync_schema.dart';

/// What a phone has in another way than it will have after joining, as the place
/// counts there. What only one side has is not in here: all of that stays.
// policy: allow-public-api shown to the person before a join.
final class Differences {
  const Differences({
    this.workouts = 0,
    this.bodyWeights = 0,
    this.plans = const [],
    this.exercises = const [],
    this.folders = const [],
    this.hasOtherSettings = false,
  });

  /// Compares what is on the [phone] with what will be there. Both are read as
  /// they are, so nothing that a merge did by mistake is left out.
  factory Differences.between(PhoneParts phone, PhoneParts after) =>
      _Finder(phone, after).find();

  final int workouts;
  final int bodyWeights;

  /// Their names on this phone.
  final List<String> plans;
  final List<String> exercises;
  final List<String> folders;

  /// The profile, the goal, how a rest is timed, or the weights of the gym.
  final bool hasOtherSettings;

  bool get isEmpty =>
      workouts == 0 &&
      bodyWeights == 0 &&
      plans.isEmpty &&
      exercises.isEmpty &&
      folders.isEmpty &&
      !hasOtherSettings;
}

final class _Finder {
  _Finder(this._phone, this._after);

  final PhoneParts _phone;
  final PhoneParts _after;
  late final _here = _rootsOf(_phone);
  late final _there = _rootsOf(_after);

  Differences find() => Differences(
    workouts: _changed(workoutTable.kind).length,
    bodyWeights: _weights(),
    plans: [
      for (final root in _here.keys)
        if (kindOf(root) == planTable.kind && _isPlanOther(root)) _nameOf(root),
    ],
    exercises: [..._changed(exerciseTable.kind).map(_nameOf)],
    folders: [..._changed(folderTable.kind).map(_nameOf)],
    hasOtherSettings: [
      profileTable.kind,
      gymTable.kind,
      'machine',
    ].any((kind) => _changed(kind).isNotEmpty),
  );

  /// The keys of every row, and of what is in it.
  static Map<String, List<String>> _rootsOf(PhoneParts parts) {
    final roots = <String, List<String>>{};
    for (final key in parts.parts.keys) {
      final kind = kindOf(key);
      if (kind == switchTable.kind) continue;
      final root = kind == entryKind
          ? parts.ownerOf(key)!
          : kind == 'machine'
          ? key
          : rootOf(key);
      (roots[root] ??= []).add(key);
    }
    return roots;
  }

  /// Those that are on both sides, but not the same.
  Iterable<String> _changed(String kind) => _here.keys.where(
    (root) =>
        kindOf(root) == kind &&
        _there.containsKey(root) &&
        !_isSame(_here[root]!, _there[root]!),
  );

  bool _isSame(List<String> here, List<String> there) =>
      here.length == there.length &&
      here.every((key) => _textOf(_phone, key) == _textOf(_after, key));

  /// Two folders with one name are put together, so only the name says whether
  /// something is in another folder than before.
  static String? _textOf(PhoneParts parts, String key) {
    final text = parts.parts[key];
    if (text == null || !text.contains('"folderId":"')) return text;
    final values = jsonDecode(text) as Map<String, Object?>;
    final folder = partKey([folderTable.kind, '${values['folderId']}']);
    return jsonEncode({...values, 'folderId': textKey(_name(parts, folder))});
  }

  /// The same plan can have come to both sides on its own, and has two ids then.
  bool _isPlanOther(String root) {
    if (_there[root] case final there?) return !_isSame(_here[root]!, there);
    final name = textKey(_nameOf(root));
    final content = _contentOf(_phone, root);
    return !_there.keys.any(
      (other) =>
          kindOf(other) == planTable.kind &&
          textKey(_name(_after, other)) == name &&
          _contentOf(_after, other) == content,
    );
  }

  /// The exercises and sets of a plan without their ids.
  static String _contentOf(PhoneParts parts, String root) => [
    for (final entry in parts.entriesOf(root))
      jsonEncode([
        for (final MapEntry(:key, :value)
            in (jsonDecode(parts.parts[entry]!) as Map).entries)
          if (key == 'sets')
            for (final set in value as List)
              {
                for (final MapEntry(:key, :value) in (set as Map).entries)
                  if (key != 'id') key: value,
              }
          else if (key != 'in')
            [key, value],
      ]),
  ].join('\n');

  String _nameOf(String root) => _name(_phone, root);

  static String _name(PhoneParts parts, String root) {
    final text = parts.parts['$root/name'] ?? parts.parts[root];
    return text == null ? '' : '${(jsonDecode(text) as Map)['name'] ?? ''}';
  }

  /// Of a day with a weight on both sides, that of the place stays.
  int _weights() {
    final there = {for (final weight in _weightsOf(_after)) weight};
    return _weightsOf(_phone).where((one) => !there.contains(one)).length;
  }

  static Iterable<(DateTime?, Object?)> _weightsOf(PhoneParts parts) => [
    for (final row in parts.rows[weightTable.table]!)
      (dayOf(row['timestamp']), row['value']),
  ];
}

/// Only one weight of a day comes from another side.
// policy: allow-public-api what counts as the same day in a join.
DateTime? dayOf(Object? timestamp) {
  final time = DateTime.tryParse('$timestamp')?.toLocal();
  return time == null ? null : DateTime(time.year, time.month, time.day);
}
