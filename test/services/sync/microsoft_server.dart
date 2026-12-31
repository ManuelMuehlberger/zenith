import 'dart:io';
import 'dart:typed_data';

import 'package:zenith/services/sync/cloud_app.dart';

import 'cloud_server.dart';

/// The part of OneDrive that the app uses, as it is described in
/// https://learn.microsoft.com/en-us/graph/api/resources/onedrive
class MicrosoftServer extends CloudServer {
  MicrosoftServer() {
    // The answer can hold it with the address of the server.
    scope = 'https://graph.microsoft.com/${CloudApp.microsoft.scopes.first}';
    isRotating = true;
  }

  /// The folder of the app in the account. Another account has another one.
  var folder = 'F4B5!1';
  var files = <String, Uint8List>{};
  String? owner = 'Sam';

  /// How many files one page of a list has.
  int page = 200;
  bool isFull = false;

  CloudApp get app => CloudApp(
    client: CloudServer.client,
    scopes: CloudApp.microsoft.scopes,
    signIn: '$address/signIn',
    token: '$address/token',
    api: '$address/v1.0/',
  );

  static Map<String, Object?> errorOf(String code) => {
    'error': {'code': code, 'message': 'For sam@a.example'},
  };

  @override
  Object get refusal => errorOf('InvalidAuthenticationToken');

  /// Where files are read. A token must not come here.
  @override
  bool isOpen(Uri uri) => uri.path.startsWith('/open/');

  static const _root = '/v1.0/me/drive/special/approot';

  @override
  void serve(HttpRequest request, Uint8List body) {
    final response = request.response;
    final path = request.uri.path;
    void say(int status, Object json) =>
        CloudServer.say(response, status, json);
    if (isOpen(request.uri)) {
      if (request.headers.value('authorization') != null) {
        return say(400, errorOf('unauthenticated'));
      }
      response.add(files[path.split('/').last]!);
      return;
    }
    if (path == _root) {
      return say(200, {
        'id': folder,
        'createdBy': {
          'application': {'displayName': 'Zenith'},
          if (owner != null) 'user': {'displayName': owner},
        },
      });
    }
    if (path == '$_root/children') return _list(request);
    final name = RegExp(
      '^$_root:/([^:/]+)(:/content)?\$',
    ).firstMatch(path)?.group(1);
    if (name == null) return say(400, errorOf('invalidRequest'));
    if (request.method == 'PUT') {
      if (isFull) return say(507, errorOf('quotaLimitReached'));
      files[name] = body;
      return say(201, {'id': 'F4B5!2', 'name': name});
    }
    if (!files.containsKey(name)) return say(404, errorOf('itemNotFound'));
    if (request.method == 'DELETE') {
      files.remove(name);
      response.statusCode = 204;
      return;
    }
    response
      ..statusCode = 302
      ..headers.set('location', '$address/open/$name?tempauth=secret');
  }

  void _list(HttpRequest request) {
    final begin = int.parse(request.uri.queryParameters[r'$skiptoken'] ?? '0');
    CloudServer.say(request.response, 200, {
      'value': [
        for (final MapEntry(:key, :value)
            in files.entries.skip(begin).take(page))
          {
            'name': key,
            'size': value.length,
            'file': {'mimeType': 'application/octet-stream'},
          },
      ],
      if (begin + page < files.length)
        '@odata.nextLink':
            '$address$_root/children?%24skiptoken=${begin + page}',
    });
  }
}
