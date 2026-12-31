import 'package:flutter/services.dart';

import 'place.dart';

/// A folder that a person picked, with its [name]. The [bookmark] is how the
/// phone finds it again, and the right to open it.
// policy: allow-public-api what the phone picker returns.
typedef PickedFolder = ({String name, String bookmark});

/// What is in a folder.
// policy: allow-public-api what the phone says about a folder.
typedef FolderListing = ({
  List<PlaceFile> files,

  /// Whether the phone keeps it the same as one on a server. Else it is likely
  /// to be on this phone alone.
  bool isCloud,

  /// To use from now on, where the phone gave another bookmark.
  String? renewed,
});

/// Folders of iCloud Drive and of other apps, which only the phone itself can
/// open. Every call throws nothing but a [PlaceError], and a file that is not
/// downloaded yet is one like any other.
// policy: allow-public-api replaced in the tests.
abstract interface class PhoneFolders {
  /// Null if the person picked none.
  Future<PickedFolder?> pick();

  Future<FolderListing> list(String bookmark);

  /// Downloads the file if it has to, and copies it to the path [to].
  Future<void> read(String bookmark, String name, String to);

  /// Copies the file at the path [from] into the folder. In a cloud it is only
  /// done once the file has arrived there, and else the file is taken away
  /// again.
  Future<void> write(String bookmark, String name, String from);

  Future<void> delete(String bookmark, String name);
}

/// The other end is `ios/Runner/FolderBridge.swift`. Files go over as paths, so
/// that no bytes pass through the isolate of the app.
// policy: allow-public-api the one implementation, on a method channel.
class PhoneFoldersService implements PhoneFolders {
  const PhoneFoldersService({this.channel = const MethodChannel(channelName)});

  static const channelName = 'zenith/folders';
  final MethodChannel channel;

  @override
  Future<PickedFolder?> pick() async => switch (await _call('pick')) {
    null => null,
    {'name': final String name, 'bookmark': final String bookmark} => (
      name: name,
      bookmark: bookmark,
    ),
    _ => throw const PlaceError(PlaceProblem.strange),
  };

  @override
  Future<FolderListing> list(String bookmark) async {
    final answer = await _call('list', {'bookmark': bookmark});
    if (answer is! Map || answer['files'] is! Map) {
      throw const PlaceError(PlaceProblem.strange);
    }
    return (
      files: [
        for (final MapEntry(:key, :value) in (answer['files'] as Map).entries)
          (name: key as String, size: value as int?),
      ],
      isCloud: answer['isCloud'] == true,
      renewed: answer['renewed'] as String?,
    );
  }

  @override
  Future<void> read(String bookmark, String name, String to) =>
      _call('read', {'bookmark': bookmark, 'name': name, 'path': to});

  @override
  Future<void> write(String bookmark, String name, String from) =>
      _call('write', {'bookmark': bookmark, 'name': name, 'path': from});

  @override
  Future<void> delete(String bookmark, String name) =>
      _call('delete', {'bookmark': bookmark, 'name': name});

  /// The phone sends the name of a [PlaceProblem] and nothing else, as errors
  /// get into the log.
  Future<Object?> _call(String method, [Map<String, String>? sent]) async {
    try {
      return await channel.invokeMethod<Object>(method, sent);
    } on PlatformException catch (error) {
      throw PlaceError(
        PlaceProblem.values.asNameMap()[error.code] ?? PlaceProblem.strange,
      );
    } on MissingPluginException {
      throw const PlaceError(PlaceProblem.unsupported);
    }
  }
}
