import 'dart:io';
import 'dart:typed_data';

import '../services/sync/place.dart';

/// A place in a folder of this computer or phone, for tests and to measure the
/// sync without a network.
// policy: allow-public-api not a part of the app.
final class FolderPlace implements Place {
  const FolderPlace(this.folder);
  final String folder;

  Future<T> _try<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PathNotFoundException {
      throw const PlaceError(PlaceProblem.gone);
    }
  }

  @override
  Future<List<PlaceFile>> list() => _try(
    () async => [
      await for (final file in Directory(folder).list())
        if (file is File)
          (name: file.uri.pathSegments.last, size: await file.length()),
    ],
  );

  @override
  Future<Uint8List> read(String name) =>
      _try(File('$folder/$name').readAsBytes);

  @override
  Future<void> write(String name, Uint8List content) =>
      _try(() => File('$folder/$name').writeAsBytes(content));

  @override
  Future<void> delete(String name) async {
    final file = File('$folder/$name');
    if (await file.exists()) await file.delete();
  }
}
