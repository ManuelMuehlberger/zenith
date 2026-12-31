import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// The setter of the factory only takes this one.
// ignore: implementation_imports, depend_on_referenced_packages
import 'package:sqflite_common/src/factory.dart';
// ignore: implementation_imports, depend_on_referenced_packages
import 'package:sqflite_common/src/mixin/factory.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/merge/merge_rows.dart';
import 'package:zenith/services/merge/read_rows.dart';
import 'package:zenith/services/sync/sync_schema.dart';

/// Real SQLite that does not wait for the disk after each write. A copy of the
/// one that comes to test/helpers/test_database.dart, until it is there.
final DatabaseFactory quickDatabaseFactory = buildDatabaseFactory(
  tag: 'quick',
  invokeMethod: (method, [arguments]) async {
    final sqlite = databaseFactoryFfiNoIsolate as SqfliteInvokeHandler;
    final result = await sqlite.invokeMethod<Object?>(method, arguments);
    if (method == 'openDatabase') {
      await sqlite.invokeMethod<Object?>('execute', {
        'id': result is Map ? result['id'] : result,
        'sql': 'PRAGMA synchronous = OFF',
      });
    }
    return result;
  },
);

/// The real database code asks for one database. This hands it the one of the
/// phone that is in use, so that several phones can run in one test.
class _InUse implements SqfliteDatabaseFactory, Database {
  Database? _database;
  final _files = quickDatabaseFactory;

  Database get _now => _database!;

  @override
  Future<Database> openDatabase(
    String path, {
    OpenDatabaseOptions? options,
  }) async => _database != null && path.endsWith('workout_tracker.db')
      ? this
      : _files.openDatabase(path, options: options);

  @override
  Database get database => this;
  @override
  bool get isOpen => true;
  @override
  String get path => _now.path;
  @override
  Batch batch() => _now.batch();
  @override
  Future<void> close() async {}
  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction txn) action, {
    bool? exclusive,
  }) => _now.transaction(action, exclusive: exclusive);
  @override
  Future<void> execute(String sql, [List<Object?>? arguments]) =>
      _now.execute(sql, arguments);
  @override
  Future<int> rawInsert(String sql, [List<Object?>? arguments]) =>
      _now.rawInsert(sql, arguments);
  @override
  Future<int> rawUpdate(String sql, [List<Object?>? arguments]) =>
      _now.rawUpdate(sql, arguments);
  @override
  Future<int> rawDelete(String sql, [List<Object?>? arguments]) =>
      _now.rawDelete(sql, arguments);
  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) => _now.rawQuery(sql, arguments);
  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) => _now.insert(
    table,
    values,
    nullColumnHack: nullColumnHack,
    conflictAlgorithm: conflictAlgorithm,
  );
  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) => _now.update(
    table,
    values,
    where: where,
    whereArgs: whereArgs,
    conflictAlgorithm: conflictAlgorithm,
  );
  @override
  Future<int> delete(String table, {String? where, List<Object?>? whereArgs}) =>
      _now.delete(table, where: where, whereArgs: whereArgs);
  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) => _now.query(
    table,
    distinct: distinct,
    columns: columns,
    where: where,
    whereArgs: whereArgs,
    groupBy: groupBy,
    having: having,
    orderBy: orderBy,
    limit: limit,
    offset: offset,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// A folder with the databases of several phones, made by the real schema code.
class PhoneLab {
  final _inUse = _InUse();
  late Directory folder;
  static Uint8List? _empty;
  var _count = 0;
  final _open = <TestPhone>[];

  Future<void> setUp() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = quickDatabaseFactory;
    SharedPreferences.setMockInitialValues({});
    folder = Directory.systemTemp.createTempSync('zenith_sync');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => folder.path,
        );
    if (_empty == null) {
      final db = await DatabaseHelper().database;
      // A few exercises of the app are enough.
      await db.delete(
        'Exercise',
        where: "slug NOT IN ('bench-press', 'squat', 'pull-up', 'leg-press')",
      );
      await db.execute('VACUUM');
      await DatabaseHelper().close();
      _empty = File('${folder.path}/workout_tracker.db').readAsBytesSync();
    }
    databaseFactory = _inUse;
  }

  Future<void> tearDown() async {
    for (final phone in _open) {
      await phone.db.close();
    }
    _open.clear();
    _inUse._database = null;
    await DatabaseHelper().close();
    databaseFactory = quickDatabaseFactory;
    folder.deleteSync(recursive: true);
  }

  String get _nextPath => '${folder.path}/phone${_count++}.db';

  /// A phone with a new database, or with the [bytes] of another one.
  Future<TestPhone> phone(String name, {Uint8List? bytes}) async {
    final phone = TestPhone._(this, name);
    await phone.putBack(bytes ?? _empty!);
    _open.add(phone);
    return phone;
  }

  /// The DAOs work with the database of [phone] from now on.
  Future<void> use(TestPhone phone) async {
    if (_inUse._database == phone.db) return;
    _inUse._database = phone.db;
    // The first use opens it.
    await DatabaseHelper().database;
  }
}

class TestPhone {
  TestPhone._(this._lab, this.name);

  final PhoneLab _lab;
  final String name;
  late Database db;
  String? _path;

  /// Opens the database as the app does from the next start on. Slower, and
  /// only needed where the app is closed in the middle of something.
  var waitsForDisk = false;

  /// Everything in the database now.
  Uint8List get bytes => File(_path!).readAsBytesSync();

  /// Makes [bytes] the database of the phone, as a restored backup does.
  Future<void> putBack(Uint8List bytes) async {
    if (_path case final path?) {
      await db.close();
      File(path).deleteSync();
    }
    final path = _lab._nextPath;
    File(path).writeAsBytesSync(bytes);
    await _open(path);
  }

  /// What is on the disk now, by the end of the file name. In the middle of a
  /// transaction that is what a phone finds after its battery went empty.
  Map<String, Uint8List> get filesNow => {
    for (final end in ['', '-journal', '-wal'])
      if (File('$_path$end') case final file when file.existsSync())
        end: file.readAsBytesSync(),
  };

  /// Starts again with the [files] of [filesNow].
  Future<void> startWith(Map<String, Uint8List> files) async {
    final path = _lab._nextPath;
    for (final MapEntry(key: end, value: bytes) in files.entries) {
      File('$path$end').writeAsBytesSync(bytes);
    }
    await db.close();
    File(_path!).deleteSync();
    await _open(path);
  }

  Future<void> _open(String path) async {
    _path = path;
    final factory = waitsForDisk
        ? databaseFactoryFfiNoIsolate
        : quickDatabaseFactory;
    db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(singleInstance: false),
    );
  }

  /// Runs [edit] with the real DAOs on this phone.
  Future<T> run<T>(Future<T> Function() edit) async {
    await _lab.use(this);
    return edit();
  }

  Future<Rows> get rows => readRows(db, tables: syncedTables);

  /// Every row of every table, also of the sync.
  Future<Map<String, List<String>>> get everything async => {
    for (final table in await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name",
    ))
      '${table['name']}': [
        for (final row in await db.rawQuery(
          'SELECT rowid AS place, * FROM ${table['name']} ORDER BY rowid',
        ))
          jsonEncode(row),
      ],
  };

  /// What a person has on the phone, row by row, worked out apart from the
  /// code of the sync. Left out are the places in the tables, the numbers that
  /// only order them, and what stays on a phone.
  Future<Map<String, List<String>>> content({bool withRunning = false}) async {
    Future<List<Map<String, Object?>>> read(String sql) => db.rawQuery(sql);
    String text(Map<String, Object?> row, [Set<String> without = const {}]) =>
        jsonEncode({
          for (final column in row.keys.toList()..sort())
            if (!without.contains(column)) column: row[column],
        });
    final result = <String, List<String>>{
      'folders': [
        for (final row in await read(
          'SELECT * FROM WorkoutFolder ORDER BY orderIndex, name COLLATE NOCASE',
        ))
          text(row, {'orderIndex'}),
      ],
      'exercises': [
        for (final row in await read(
          'SELECT * FROM Exercise WHERE isCustom = 1 ORDER BY slug',
        ))
          text(row, {'loadsPlates'}),
      ],
      for (final (table, order, without) in const [
        ('WeightEntry', 'id', {'userDataId'}),
        ('GymMachine', 'gymId, exerciseSlug', <String>{}),
        ('Gym', 'id', <String>{}),
        ('ExerciseSwitch', 'workoutId, switchedAt, fromSlug, toSlug', {'id'}),
        ('UserData', 'id', {'id'}),
      ])
        table: [
          for (final row in await read('SELECT * FROM $table ORDER BY $order'))
            text(row, without),
        ],
    };
    final setsOf = grouped(
      await read('SELECT * FROM WorkoutSet ORDER BY setIndex, rowid'),
      'workoutExerciseId',
    );
    final entries = await read(
      'SELECT * FROM WorkoutExercise ORDER BY orderIndex, rowid',
    );
    final awards = await read('SELECT * FROM WorkoutAchievement ORDER BY id');
    List<String> children(String column, Object? id) => [
      for (final entry in entries)
        if (entry[column] == id) ...[
          text(entry, {'orderIndex'}),
          for (final set in setsOf[entry['id']] ?? const <Row>[])
            '  ${text(set, {'setIndex'})}',
        ],
    ];
    result['plans'] = [
      for (final plan in await read('''
        SELECT * FROM WorkoutTemplate
        ORDER BY folderId IS NOT NULL, folderId, orderIndex, rowid
      ''')) ...[
        text(plan, {'orderIndex'}),
        ...children('workoutTemplateId', plan['id']),
      ],
    ];
    result['workouts'] = [
      for (final workout in await read(
        'SELECT * FROM Workout ${withRunning ? '' : 'WHERE status = 2'} '
        'ORDER BY id',
      )) ...[
        text(workout),
        ...children('workoutId', workout['id']),
        for (final award in awards)
          if (award['workoutId'] == workout['id']) '  ${text(award)}',
      ],
    ];
    return result;
  }
}

/// Fails with the first difference instead of with two long texts.
void expectSameContent(
  Map<String, List<String>> actual,
  Map<String, List<String>> expected, {
  String reason = '',
}) {
  for (final MapEntry(:key, :value) in expected.entries) {
    final other = actual[key]!;
    for (var i = 0; i < max(value.length, other.length); i++) {
      final a = i < other.length ? other[i] : 'nothing';
      final b = i < value.length ? value[i] : 'nothing';
      if (a != b) fail('$reason: $key differ at $i\n  $a\n  $b');
    }
  }
}
