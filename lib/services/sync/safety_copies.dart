import 'dart:io';

import '../database_safety.dart';

/// The data of the phone could not be copied, so nothing was joined.
// policy: allow-public-api the page says that nothing happened.
final class NoSafetyCopy implements Exception {
  const NoSafetyCopy();
  @override
  String toString() => 'NoSafetyCopy';
}

/// Copies of the whole database from before a phone joined, next to it. Each
/// has its own number, so that none is ever written over.
// policy: allow-public-api what a join can be taken back with.
final class SafetyCopies {
  const SafetyCopies(this._files);

  final DatabaseFiles _files;

  /// Joining again and again must not fill up the phone.
  static const _most = 3;

  static const _start = 'before-sync-';

  /// The folder of the app moves with an update on iPhone, so only the name is
  /// kept anywhere.
  String pathOf(String name) => '${_files.path}.$name';

  /// The names, from the oldest on.
  Future<List<String>> list() async => [
    for (final number in await _numbers()) '$_start$number',
  ];

  Future<List<int>> _numbers() async {
    final start = pathOf(_start);
    return [
      await for (final file in File(_files.path).parent.list())
        if (file.path.startsWith(start))
          ?int.tryParse(file.path.substring(start.length)),
    ]..sort();
  }

  /// Copies the data and checks the copy. Returns its name, or throws a
  /// [NoSafetyCopy].
  Future<String> make() async {
    final name = '$_start${((await _numbers()).lastOrNull ?? 0) + 1}';
    final state = await _files.inspect(_files.path, keepAs: pathOf(name));
    if (state != DatabaseState.good) throw const NoSafetyCopy();
    return name;
  }

  Future<void> remove(String name) =>
      DatabaseFiles.deleteIfExists(pathOf(name));

  /// Keeps the last ones.
  Future<void> thin() async {
    final all = await list();
    for (final name in all.take(all.length > _most ? all.length - _most : 0)) {
      await remove(name);
    }
  }
}
