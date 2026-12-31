import 'dart:io';

import 'package:zenith/services/sync/phone_folders.dart';
import 'package:zenith/services/sync/place.dart';

/// Picked folders as an iPhone shows them: what lies in [cloud], as far as it
/// has arrived on this phone.
class FakeFolders implements PhoneFolders {
  FakeFolders(this.cloud);

  /// Shared by all phones.
  Directory cloud;

  /// What fails, whatever is asked.
  PlaceProblem? problem;

  /// What fails when something is written. The file does not stay then.
  PlaceProblem? writeProblem;

  /// What this phone has not heard of yet.
  final hidden = <String>{};

  /// Nothing of another phone is here before this one has written something.
  var isBehind = false;

  /// Listed without a size, as an old iPhone does before it has downloaded it.
  final notDownloaded = <String>{};
  var isCloud = true;

  /// The next list says that the bookmark is old.
  var isStale = false;
  var isPicked = true;
  var bookmark = 'bookmark 1';
  final calls = <String>[];

  void _open(String call, String bookmark) {
    calls.add(call);
    if (problem case final problem?) throw PlaceError(problem);
    if (bookmark != this.bookmark) throw const PlaceError(PlaceProblem.refused);
    if (!cloud.existsSync()) throw const PlaceError(PlaceProblem.gone);
  }

  @override
  Future<PickedFolder?> pick() async =>
      isPicked ? (name: 'Backups', bookmark: bookmark) : null;

  @override
  Future<FolderListing> list(String bookmark) async {
    _open('list', bookmark);
    if (isStale) {
      isStale = false;
      this.bookmark = 'bookmark 2';
    }
    return (
      files: [
        if (!isBehind)
          for (final file in cloud.listSync().whereType<File>())
            if (file.uri.pathSegments.last case final name
                when !hidden.contains(name))
              (
                name: name,
                size: notDownloaded.contains(name) ? null : file.lengthSync(),
              ),
      ],
      isCloud: isCloud,
      renewed: this.bookmark == bookmark ? null : this.bookmark,
    );
  }

  @override
  Future<void> read(String bookmark, String name, String to) async {
    _open('read $name', bookmark);
    final file = File('${cloud.path}/$name');
    if (!file.existsSync()) throw const PlaceError(PlaceProblem.gone);
    notDownloaded.remove(name);
    file.copySync(to);
  }

  @override
  Future<void> write(String bookmark, String name, String from) async {
    _open('write $name', bookmark);
    if (writeProblem case final problem?) throw PlaceError(problem);
    File(from).copySync('${cloud.path}/$name');
    isBehind = false;
  }

  @override
  Future<void> delete(String bookmark, String name) async {
    _open('delete $name', bookmark);
    final file = File('${cloud.path}/$name');
    if (!file.existsSync()) throw const PlaceError(PlaceProblem.gone);
    file.deleteSync();
  }
}
