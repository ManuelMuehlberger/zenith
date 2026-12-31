import 'dart:io';
import 'dart:typed_data';

import 'cloud_app.dart';
import 'cloud_calls.dart';
import 'cloud_tokens.dart';
import 'place.dart';
import 'place_http.dart';
import 'state_file.dart';
import 'webdav_listing.dart';

/// The folder that OneDrive gives to this app in the account of a person, who can
/// see it below "Apps". The app has no right to anything else.
/// https://learn.microsoft.com/en-us/graph/onedrive-sharepoint-appfolder
///
/// Every account has one, and OneDrive makes a new one where it was deleted. So
/// the folder is known by its id, and another one is never taken for it.
// policy: allow-public-api one kind of place.
final class OneDrivePlace implements Place {
  OneDrivePlace(
    this._app,
    AccessTokens tokens, {
    this.folder = '',
    PlacePatience patience = const PlacePatience(),
    Future<void> Function(Duration) wait = Future<void>.delayed,
  }) : _calls = CloudCalls(
         tokens,
         http: PlaceHttp(patience: patience),
         wait: wait,
       );

  final CloudApp _app;
  final CloudCalls _calls;

  /// The id of the folder. Empty before [root].
  final String folder;

  static const _root = 'me/drive/special/approot';

  /// The folder of the account, and the name of the person if OneDrive tells.
  Future<({String id, String owner})> root() async {
    final json = await _json(_app.at(_root, {r'$select': 'id,createdBy'}));
    return (
      id: switch (json['id']) {
        final String id when id.isNotEmpty => id,
        _ => throw const PlaceError(PlaceProblem.strange),
      },
      owner: switch (json['createdBy']) {
        {'user': {'displayName': final String name}} => name,
        _ => '',
      },
    );
  }

  /// Every page, or nothing: a part of a list would look as if files were gone.
  @override
  Future<List<PlaceFile>> list() async {
    if ((await root()).id != folder) throw const PlaceError(PlaceProblem.gone);
    final found = <PlaceFile>[];
    final seen = <Uri>{};
    Uri? page = _app.at('$_root/children', {
      r'$select': 'name,size,file',
      r'$top': '1000',
    });
    while (page != null) {
      // Else it would go round for ever.
      if (!seen.add(page)) throw const PlaceError(PlaceProblem.strange);
      final json = await _json(page);
      final files = json['value'];
      if (files is! List) throw const PlaceError(PlaceProblem.strange);
      for (final file in files) {
        if (file case {
          'name': final String name,
          'file': Map(),
        } when isPlainName(name)) {
          found.add((name: name, size: int.tryParse('${file['size']}')));
        }
      }
      page = _nextOf(json);
    }
    return found;
  }

  Uri? _nextOf(Map<String, Object?> json) {
    final next = json['@odata.nextLink'];
    if (next == null) return null;
    final uri = next is String ? Uri.tryParse(next) : null;
    // The token goes to no other server.
    return uri != null && uri.origin == Uri.parse(_app.api).origin
        ? uri
        : throw const PlaceError(PlaceProblem.strange);
  }

  /// OneDrive leads to an address that needs no token, and must not get it.
  /// https://learn.microsoft.com/en-us/graph/api/driveitem-get-content
  @override
  Future<Uint8List> read(String name) async {
    final answer = await _calls.call(
      'GET',
      _fileAt(name, isContent: true),
      most: StateFile.mostBytes,
      onward: (from, to) => to.scheme == from.scheme ? const {} : null,
    );
    if (answer.status != HttpStatus.ok) throw _problemOf(answer);
    return answer.bytes;
  }

  /// The same name only ever gets the same content, so it can be done twice.
  /// https://learn.microsoft.com/en-us/graph/api/driveitem-put-content
  @override
  Future<void> write(String name, Uint8List content) async {
    final answer = await _calls.call(
      'PUT',
      _fileAt(name, isContent: true),
      headers: {HttpHeaders.contentTypeHeader: 'application/octet-stream'},
      body: content,
    );
    if (answer.status != HttpStatus.ok && answer.status != HttpStatus.created) {
      throw _problemOf(answer);
    }
  }

  @override
  Future<void> delete(String name) async {
    final answer = await _calls.call('DELETE', _fileAt(name));
    const done = {HttpStatus.ok, HttpStatus.noContent, HttpStatus.notFound};
    if (!done.contains(answer.status)) throw _problemOf(answer);
  }

  Uri _fileAt(String name, {bool isContent = false}) => isPlainName(name)
      ? _app.at('$_root:/$name${isContent ? ':/content' : ''}')
      : throw const PlaceError(PlaceProblem.strange);

  Future<Map<String, Object?>> _json(Uri uri) async {
    final answer = await _calls.call('GET', uri);
    if (answer.status != HttpStatus.ok) throw _problemOf(answer);
    return readJson(answer);
  }

  /// https://learn.microsoft.com/en-us/graph/errors
  static PlaceError _problemOf(PlaceAnswer answer) {
    final code = switch (readJson(answer)) {
      {'error': {'code': final String code}} => code,
      _ => null,
    };
    return PlaceError(switch (answer.status) {
      HttpStatus.insufficientStorage => PlaceProblem.full,
      _ when code == 'quotaLimitReached' => PlaceProblem.full,
      HttpStatus.notFound => PlaceProblem.gone,
      HttpStatus.forbidden => PlaceProblem.refused,
      _ => PlaceProblem.strange,
    });
  }
}
