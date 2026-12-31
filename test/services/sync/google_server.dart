import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:zenith/services/sync/cloud_app.dart';

import 'cloud_server.dart';

/// One thing in a Google Drive.
class DriveItem {
  DriveItem(this.id, this.name, {this.parent, this.content});
  final String id;
  String name;
  final String? parent;

  /// Null for a folder.
  Uint8List? content;
  Map<String, Object?> properties = const {};
  bool isTrashed = false;
}

/// The part of Google Drive that the app uses, as it is described in
/// https://developers.google.com/workspace/drive/api/reference/rest/v3
class GoogleServer extends CloudServer {
  GoogleServer() {
    scope = CloudApp.google.scopes.first;
  }

  /// What is in the account. Another one has other things.
  var items = <String, DriveItem>{};
  var _next = 0;
  final _sessions = <String, Map<String, Object?>>{};

  /// How many files one page of a list has.
  int page = 1000;

  /// Names that the list does not know yet.
  final unlisted = <String>{};
  bool isFull = false;
  String account = 'sam@a.example';

  CloudApp get app => CloudApp(
    client: CloudServer.client,
    scopes: CloudApp.google.scopes,
    signIn: '$address/signIn',
    token: '$address/token',
    api: '$address/',
  );

  Iterable<DriveItem> get folders =>
      items.values.where((item) => item.content == null);
  Iterable<DriveItem> get files =>
      items.values.where((item) => item.content != null);

  DriveItem add(String name, {String? parent, List<int>? content}) {
    final id = 'id-${_next++}';
    return items[id] = DriveItem(
      id,
      name,
      parent: parent,
      content: content == null ? null : Uint8List.fromList(content),
    );
  }

  static Map<String, Object?> errorOf(int code, String reason) => {
    'error': {
      'errors': [
        {'domain': 'global', 'reason': reason, 'message': 'For sam@a.example'},
      ],
      'code': code,
      'message': 'For sam@a.example',
    },
  };

  @override
  Object get refusal => errorOf(401, 'authError');

  bool _isTrashed(DriveItem item) =>
      item.isTrashed || (items[item.parent]?.isTrashed ?? false);

  @override
  void serve(HttpRequest request, Uint8List body) {
    final response = request.response;
    final uri = request.uri;
    final path = uri.pathSegments;
    switch ((request.method, path)) {
      case ('GET', ['drive', 'v3', 'about']):
        CloudServer.say(response, 200, {
          'user': {'emailAddress': account},
        });
      case ('GET', ['drive', 'v3', 'files']):
        _list(response, uri.queryParameters);
      case ('POST', ['drive', 'v3', 'files']):
        final json = jsonDecode(utf8.decode(body)) as Map<String, Object?>;
        final folder = add(json['name']! as String)
          ..properties = json['properties']! as Map<String, Object?>;
        CloudServer.say(response, 200, {'id': folder.id});
      case ('POST', ['upload', 'drive', 'v3', 'files']):
        _begin(response, jsonDecode(utf8.decode(body)) as Map<String, Object?>);
      case ('PUT', ['upload', 'drive', 'v3', 'files']):
        final json = _sessions.remove(uri.queryParameters['upload_id']);
        if (json == null) return _missing(response);
        final file = add(
          json['name']! as String,
          parent: (json['parents']! as List).single as String,
          content: body,
        );
        CloudServer.say(response, 200, {'id': file.id, 'name': file.name});
      case (_, ['drive', 'v3', 'files', final id]):
        final item = items[id];
        if (item == null) return _missing(response);
        _one(request, item);
      default:
        CloudServer.say(response, 400, errorOf(400, 'badRequest'));
    }
  }

  void _missing(HttpResponse response) =>
      CloudServer.say(response, 404, errorOf(404, 'notFound'));

  void _one(HttpRequest request, DriveItem item) {
    final response = request.response;
    if (request.method == 'DELETE') {
      items.remove(item.id);
      response.statusCode = 204;
    } else if (request.uri.queryParameters['alt'] == 'media') {
      response
        ..headers.contentType = ContentType.binary
        ..add(item.content!);
    } else {
      CloudServer.say(response, 200, {
        'id': item.id,
        'trashed': _isTrashed(item),
      });
    }
  }

  void _begin(HttpResponse response, Map<String, Object?> json) {
    final parent = (json['parents']! as List).single;
    if (!items.containsKey(parent)) return _missing(response);
    if (isFull) {
      return CloudServer.say(
        response,
        403,
        errorOf(403, 'storageQuotaExceeded'),
      );
    }
    final id = 'session-${_next++}';
    _sessions[id] = json;
    response.headers.set(
      'location',
      '$address/upload/drive/v3/files?uploadType=resumable&upload_id=$id',
    );
  }

  static final _parent = RegExp("'([^']+)' in parents");
  static final _name = RegExp("^name = '([^']+)'");

  void _list(HttpResponse response, Map<String, String> query) {
    final asked = query['q']!;
    final parent = _parent.firstMatch(asked)?.group(1);
    final name = _name.firstMatch(asked)?.group(1);
    final isFolders = asked.contains('vnd.google-apps.folder');
    final found = [
      for (final item in items.values)
        if (!_isTrashed(item) &&
            !unlisted.contains(item.name) &&
            (isFolders
                ? item.properties['trainingBackup'] == '1'
                : item.content != null &&
                      item.parent == parent &&
                      (name == null || item.name == name)))
          item,
    ];
    final begin = int.parse(query['pageToken'] ?? '0');
    CloudServer.say(response, 200, {
      'files': [
        for (final item in found.skip(begin).take(page))
          {
            'id': item.id,
            'name': item.name,
            if (item.content case final content?) 'size': '${content.length}',
          },
      ],
      'incompleteSearch': false,
      if (begin + page < found.length) 'nextPageToken': '${begin + page}',
    });
  }
}
