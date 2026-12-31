import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'new_id.dart';
import 'phone_folders.dart';
import 'place.dart';
import 'state_file.dart';
import 'webdav_listing.dart';

/// A folder that a person picked on the phone, such as one in iCloud Drive.
///
/// What the phone shows of such a folder can be behind, and another folder can
/// have taken its place, after a change of the account for example. So the
/// folder has a mark: a file with an id, which every phone remembers. Without it
/// this is not the folder, or not all of it is here yet, and in both cases it
/// must not look like an empty one.
// policy: allow-public-api one kind of place.
final class PhoneFolderPlace implements Place {
  PhoneFolderPlace(
    this._folders,
    this._bookmark, {
    this.mark = '',
    this.onRenewed,
    this.patience = const Duration(minutes: 4),
  });

  final PhoneFolders _folders;
  String _bookmark;

  /// Empty before [leaveMark].
  final String mark;

  /// The phone gave another bookmark for the same folder.
  final Future<void> Function(String bookmark)? onRenewed;

  /// Longer than what the phone itself waits, which is 2 minutes and 10 seconds
  /// for a whole call (`patience` and `tidying` in `PhoneFolder.swift`). So this
  /// only ends a call that the system does not come back from. The phone may
  /// still finish such a call: a file that then stays is one of this phone that
  /// it does not know. The next run takes another id because of it and sends
  /// everything again, as after an answer that was lost, so nothing is missing.
  final Duration patience;

  static final _marks = RegExp(r'^place\.([0-9a-z]{16})\.zen$');
  static const _cloud = 'cloud:';
  static const _phone = 'phone:';

  static String markIn(String address) => address.split(':').last;

  /// Whether the folder at [address] is likely to be on this phone alone.
  static bool isOnlyHere(String address) => address.startsWith(_phone);

  /// Finds the mark of the folder or gives it one, and returns its address. In a
  /// cloud the mark counts as written once it has arrived there. So an account
  /// that is full or signed out shows here, and an empty folder is only believed
  /// if it still looks empty then.
  Future<String> leaveMark() async {
    var listing = await _look();
    if (_marksIn(listing).isEmpty) {
      final id = newSyncId();
      await write('place.$id.zen', utf8.encode(id));
      listing = await _look();
    }
    final marks = _marksIn(listing);
    if (marks.isEmpty) throw const PlaceError(PlaceProblem.strange);
    // The same on all phones, should two of them have left one at once.
    return '${listing.isCloud ? _cloud : _phone}${(marks..sort()).first}';
  }

  static List<String> _marksIn(FolderListing listing) => [
    for (final (:name, size: _) in listing.files)
      ?_marks.firstMatch(name)?.group(1),
  ];

  Future<FolderListing> _look() async {
    final listing = await _wait(_folders.list(_bookmark));
    if (listing.renewed case final renewed?) {
      _bookmark = renewed;
      await onRenewed?.call(renewed);
    }
    return listing;
  }

  @override
  Future<List<PlaceFile>> list() async {
    final listing = await _look();
    if (!_marksIn(listing).contains(mark)) {
      throw const PlaceError(PlaceProblem.gone);
    }
    return [
      for (final file in listing.files)
        if (!_marks.hasMatch(file.name)) file,
    ];
  }

  @override
  Future<Uint8List> read(String name) => _besides((path) async {
    await _wait(_folders.read(_bookmark, _plain(name), path));
    final file = File(path);
    if (await file.length() > StateFile.mostBytes) {
      throw const PlaceError(PlaceProblem.strange);
    }
    return file.readAsBytes();
  });

  @override
  Future<void> write(String name, Uint8List content) => _besides((path) async {
    await File(path).writeAsBytes(content, flush: true);
    await _wait(_folders.write(_bookmark, _plain(name), path));
  });

  @override
  Future<void> delete(String name) async {
    try {
      await _wait(_folders.delete(_bookmark, _plain(name)));
    } on PlaceError catch (error) {
      if (error.problem != PlaceProblem.gone) rethrow;
    }
  }

  static String _plain(String name) =>
      isPlainName(name) ? name : throw const PlaceError(PlaceProblem.strange);

  Future<T> _wait<T>(Future<T> answer) => answer.timeout(
    patience,
    onTimeout: () => throw const PlaceError(PlaceProblem.offline),
  );

  /// Uses the path of a file that is gone afterwards.
  Future<T> _besides<T>(Future<T> Function(String path) use) async {
    final Directory folder;
    try {
      folder = await Directory.systemTemp.createTemp('folder');
    } on FileSystemException {
      throw const PlaceError(PlaceProblem.strange);
    }
    try {
      return await use('${folder.path}/file');
    } on FileSystemException {
      // The phone said that it copied it and did not, or has no room itself.
      throw const PlaceError(PlaceProblem.strange);
    } finally {
      await folder.delete(recursive: true).catchError((_) => folder);
    }
  }
}
