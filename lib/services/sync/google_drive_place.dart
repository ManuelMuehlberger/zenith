import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'cloud_app.dart';
import 'cloud_calls.dart';
import 'cloud_tokens.dart';
import 'place.dart';
import 'place_http.dart';
import 'place_names.dart';
import 'state_file.dart';
import 'webdav_listing.dart';

typedef _DriveFile = ({String id, String name, int? size});

/// A folder in the Google Drive of a person, which they can see there. The app
/// has the right to its own files only.
/// https://developers.google.com/workspace/drive/api/reference/rest/v3
///
/// The folder is known by its id, never by its name. So it can be renamed, and
/// that of another account can never be taken for it.
// policy: allow-public-api one kind of place.
final class GoogleDrivePlace implements Place {
  GoogleDrivePlace(
    this._app,
    AccessTokens tokens, {
    this.folder = '',
    PlacePatience patience = const PlacePatience(),
    Future<void> Function(Duration) wait = Future<void>.delayed,
  }) : _calls = CloudCalls(
         tokens,
         http: PlaceHttp(patience: patience),
         isBusy: (answer) => _busy.contains(_reasonOf(answer)),
         wait: wait,
       );

  final CloudApp _app;
  final CloudCalls _calls;

  /// The id of the folder. Empty before [findFolder].
  final String folder;

  /// What has a name. Drive allows that for more than one, and either will do,
  /// as a name is only ever given to one content.
  final _known = <String, List<_DriveFile>>{};

  static const _folderType = 'application/vnd.google-apps.folder';

  /// Marks the folder, whatever it is called now or later. It does not depend
  /// on the name of the app.
  static const _mark = 'trainingBackup';

  /// https://developers.google.com/workspace/drive/api/guides/handle-errors
  static const _busy = {
    'rateLimitExceeded',
    'userRateLimitExceeded',
    'dailyLimitExceeded',
  };
  static const _full = {
    'storageQuotaExceeded',
    'activeItemCreationLimitExceeded',
    'numChildrenInNonRootLimitExceeded',
  };

  /// The address of the account, for the person.
  Future<String> account() async {
    final json = await _json('GET', 'drive/v3/about', {
      'fields': 'user(emailAddress)',
    });
    return switch (json) {
      {'user': {'emailAddress': final String address}} => address,
      _ => throw const PlaceError(PlaceProblem.strange),
    };
  }

  /// The id of the folder that phones of this account save in, or of a new one.
  /// Two phones can each have made one. The [before] one counts then, and else
  /// the oldest with something in it.
  Future<String> findFolder({String before = ''}) async {
    final found = await _search(
      "mimeType = '$_folderType' and trashed = false and "
      "properties has { key='$_mark' and value='1' }",
      order: 'createdTime',
    );
    final ids = [for (final one in found) one.id];
    if (ids.contains(before)) return before;
    if (ids.length > 1) {
      for (final id in ids) {
        if ((await _search(_inFolder(id))).isNotEmpty) return id;
      }
    }
    return ids.firstOrNull ?? await _makeFolder();
  }

  /// Not repeated after an answer that was lost, as that could make two.
  Future<String> _makeFolder() async {
    final json = await _json(
      'POST',
      'drive/v3/files',
      {'fields': 'id'},
      body: {
        'name': PlaceNames.folder,
        'mimeType': _folderType,
        'properties': {_mark: '1'},
      },
    );
    return _idOf(json);
  }

  /// Files of a folder in the trash, or of one that this account does not know,
  /// are listed as none at all. So the folder itself is asked for first.
  @override
  Future<List<PlaceFile>> list() async {
    final json = await _json('GET', 'drive/v3/files/$folder', {
      'fields': 'id,trashed',
    });
    if (_idOf(json) != folder || json['trashed'] != false) {
      throw const PlaceError(PlaceProblem.gone);
    }
    _known.clear();
    for (final file in await _search(_inFolder(folder))) {
      if (isPlainName(file.name)) (_known[file.name] ??= []).add(file);
    }
    return [
      for (final files in _known.values)
        for (final (id: _, :name, :size) in files) (name: name, size: size),
    ];
  }

  static String _inFolder(String id) => "'$id' in parents and trashed = false";

  /// Every page, or nothing: a part of a list would look as if files were gone.
  Future<List<_DriveFile>> _search(String query, {String? order}) async {
    final found = <_DriveFile>[];
    String? page;
    do {
      final json = await _json('GET', 'drive/v3/files', {
        'q': query,
        'spaces': 'drive',
        'pageSize': '1000',
        'fields': 'nextPageToken,incompleteSearch,files(id,name,size)',
        'orderBy': ?order,
        'pageToken': ?page,
      });
      final files = json['files'];
      if (files is! List) throw const PlaceError(PlaceProblem.strange);
      if (json['incompleteSearch'] == true) {
        throw const PlaceError(PlaceProblem.offline);
      }
      for (final file in files) {
        if (file case {
          'id': final String id,
          'name': final String name,
        } when _id.hasMatch(id)) {
          found.add((
            id: id,
            name: name,
            size: int.tryParse('${file['size']}'),
          ));
        } else {
          throw const PlaceError(PlaceProblem.strange);
        }
      }
      final next = json['nextPageToken'];
      if (next is! String?) throw const PlaceError(PlaceProblem.strange);
      // Else it would go round for ever.
      if (next != null && next == page) {
        throw const PlaceError(PlaceProblem.strange);
      }
      page = next;
    } while (page != null);
    return found;
  }

  Future<List<_DriveFile>> _find(String name) async => _known[_plain(name)] =
      await _search("name = '$name' and ${_inFolder(folder)}");

  /// Of two files with this name the larger one, as the other can be cut.
  @override
  Future<Uint8List> read(String name) async {
    final files = [...?_known[_plain(name)]];
    if (files.isEmpty) files.addAll(await _find(name));
    files.sort((a, b) => (b.size ?? 0).compareTo(a.size ?? 0));
    for (final file in files) {
      final answer = await _calls.call(
        'GET',
        _app.at('drive/v3/files/${file.id}', {'alt': 'media'}),
        most: StateFile.mostBytes,
      );
      if (answer.status == HttpStatus.ok) return answer.bytes;
      if (answer.status != HttpStatus.notFound) throw _problemOf(answer);
    }
    throw const PlaceError(PlaceProblem.gone);
  }

  /// In two steps, so that a file is only there once all of it has arrived.
  /// https://developers.google.com/workspace/drive/api/guides/manage-uploads
  @override
  Future<void> write(String name, Uint8List content) async {
    const type = 'application/octet-stream';
    final begun = await _calls.call(
      'POST',
      _app.at('upload/drive/v3/files', {'uploadType': 'resumable'}),
      headers: {
        HttpHeaders.contentTypeHeader: _jsonType,
        'x-upload-content-type': type,
        'x-upload-content-length': '${content.length}',
      },
      body: utf8.encode(
        jsonEncode({
          'name': _plain(name),
          'parents': [folder],
          'mimeType': type,
        }),
      ),
    );
    if (begun.status != HttpStatus.ok) throw _problemOf(begun);
    final session = Uri.tryParse(
      begun.headers.value(HttpHeaders.locationHeader) ?? '',
    );
    final api = Uri.parse(_app.api);
    // The training and the token go to no other server.
    if (session == null ||
        session.scheme != api.scheme ||
        session.port != api.port ||
        session.host != api.host) {
      throw const PlaceError(PlaceProblem.strange);
    }
    final answer = await _calls.call(
      'PUT',
      session,
      headers: {HttpHeaders.contentTypeHeader: type},
      body: content,
      isOnce: true,
    );
    // The session is over, not the folder.
    if (answer.status == HttpStatus.notFound) {
      throw const PlaceError(PlaceProblem.offline);
    }
    if (answer.status != HttpStatus.ok && answer.status != HttpStatus.created) {
      throw _problemOf(answer);
    }
    final id = _idOf(readJson(answer));
    (_known[name] ??= []).add((id: id, name: name, size: content.length));
  }

  @override
  Future<void> delete(String name) async {
    final ids = {
      for (final file in [...?_known[_plain(name)], ...await _find(name)])
        file.id,
    };
    for (final id in ids) {
      final answer = await _calls.call('DELETE', _app.at('drive/v3/files/$id'));
      const done = {HttpStatus.ok, HttpStatus.noContent, HttpStatus.notFound};
      if (!done.contains(answer.status)) throw _problemOf(answer);
    }
    _known.remove(name);
  }

  static const _jsonType = 'application/json; charset=utf-8';

  Future<Map<String, Object?>> _json(
    String method,
    String path,
    Map<String, String> query, {
    Map<String, Object?>? body,
  }) async {
    final answer = await _calls.call(
      method,
      _app.at(path, query),
      headers: {if (body != null) HttpHeaders.contentTypeHeader: _jsonType},
      body: body == null ? const [] : utf8.encode(jsonEncode(body)),
      isOnce: body != null,
    );
    if (answer.status != HttpStatus.ok) throw _problemOf(answer);
    return readJson(answer);
  }

  static String _plain(String name) =>
      isPlainName(name) ? name : throw const PlaceError(PlaceProblem.strange);

  static String _idOf(Map<String, Object?> json) => switch (json['id']) {
    final String id when _id.hasMatch(id) => id,
    _ => throw const PlaceError(PlaceProblem.strange),
  };
  static final _id = RegExp(r'^[A-Za-z0-9_-]+$');

  static String? _reasonOf(PlaceAnswer answer) =>
      answer.status != HttpStatus.forbidden
      ? null
      : switch (readJson(answer)) {
          {'error': {'errors': [{'reason': final String reason}, ...]}} =>
            reason,
          _ => null,
        };

  static PlaceError _problemOf(PlaceAnswer answer) =>
      PlaceError(switch (answer.status) {
        HttpStatus.notFound => PlaceProblem.gone,
        HttpStatus.forbidden when _full.contains(_reasonOf(answer)) =>
          PlaceProblem.full,
        // Also what the owner of a company account does not allow.
        HttpStatus.forbidden => PlaceProblem.refused,
        _ => PlaceProblem.strange,
      });
}
