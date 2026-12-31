import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// A small WebDAV server on this computer. It keeps one folder in memory, and a
/// test can answer any request itself.
class DavServer {
  DavServer._(this._server, this._scheme) {
    _server.listen(_answer);
  }

  static Future<DavServer> start({SecurityContext? secure}) async {
    final here = InternetAddress.loopbackIPv4;
    return DavServer._(
      secure == null
          ? await HttpServer.bind(here, 0)
          : await HttpServer.bindSecure(here, 0, secure),
      secure == null ? 'http' : 'https',
    );
  }

  final HttpServer _server;
  final String _scheme;
  static const login = 'sam:pass wörd';

  final files = <String, Uint8List>{};

  /// Whether the folder is there.
  bool hasFolder = true;

  /// Every request, as `METHOD path`.
  final requests = <String>[];

  /// The header with the password of each request.
  final logins = <String?>[];

  /// Answers a request itself and returns true, or leaves it to the server.
  Future<bool> Function(HttpRequest request)? instead;

  int get port => _server.port;
  String get address => '$_scheme://127.0.0.1:$port/dav';
  static const _path = '/dav/Zenith/';

  bool isOpen = true;

  Future<void> stop() {
    isOpen = false;
    return _server.close(force: true);
  }

  Future<void> _answer(HttpRequest request) async {
    requests.add('${request.method} ${request.uri.path}');
    logins.add(request.headers.value('authorization'));
    try {
      if (await instead?.call(request) ?? false) return;
      final body = await request.fold(
        BytesBuilder(),
        (all, piece) => all..add(piece),
      );
      _serve(request, body.takeBytes());
      await request.response.close();
    } on IOException {
      // The other side left.
    }
  }

  void _serve(HttpRequest request, Uint8List body) {
    final response = request.response;
    final path = request.uri.path;
    final wanted = 'Basic ${base64Encode(utf8.encode(login))}';
    if (request.headers.value('authorization') != wanted) {
      response.statusCode = 401;
    } else if (request.method == 'MKCOL' && path == _path) {
      response.statusCode = hasFolder ? 405 : 201;
      hasFolder = true;
    } else if (!hasFolder || !path.startsWith(_path)) {
      response.statusCode = request.method == 'PUT' ? 409 : 404;
    } else {
      _serveFile(request, path.substring(_path.length), body);
    }
  }

  void _serveFile(HttpRequest request, String name, Uint8List body) {
    final response = request.response;
    switch (request.method) {
      case 'PROPFIND':
        response
          ..statusCode = 207
          ..headers.contentType = ContentType('application', 'xml')
          ..write(listing());
      case 'PUT':
        files[name] = body;
        response.statusCode = 201;
      case 'DELETE':
        response.statusCode = files.remove(name) == null ? 404 : 204;
      case 'GET' when files.containsKey(name):
        response.add(files[name]!);
      default:
        response.statusCode = 404;
    }
  }

  String listing() => multistatus([
    folderEntry('/dav/Zenith/'),
    for (final MapEntry(:key, :value) in files.entries)
      fileEntry('/dav/Zenith/$key', value.length),
  ]);
}

String multistatus(List<String> entries) =>
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<D:multistatus xmlns:D="DAV:">${entries.join('\n')}</D:multistatus>';

String folderEntry(String href) =>
    '<D:response><D:href>$href</D:href><D:propstat><D:prop>'
    '<D:resourcetype><D:collection/></D:resourcetype></D:prop>'
    '<D:status>HTTP/1.1 200 OK</D:status></D:propstat>'
    '<D:propstat><D:prop><D:getcontentlength/></D:prop>'
    '<D:status>HTTP/1.1 404 Not Found</D:status></D:propstat></D:response>';

String fileEntry(String href, Object? size) =>
    '<D:response><D:href>$href</D:href><D:propstat><D:prop>'
    '<D:resourcetype/>'
    '${size == null ? '' : '<D:getcontentlength>$size</D:getcontentlength>'}'
    '</D:prop><D:status>HTTP/1.1 200 OK</D:status></D:propstat></D:response>';

/// Made for these tests only, for this computer. No phone trusts it.
const certificate = '''
-----BEGIN CERTIFICATE-----
MIIBjjCCATWgAwIBAgIUGGL65035cgg80PDwQu6RPVe62PQwCgYIKoZIzj0EAwIw
FDESMBAGA1UEAwwJbG9jYWxob3N0MCAXDTE5MDEwMTAwMDAwMFoYDzIxMTgwMTAx
MDAwMDAwWjAUMRIwEAYDVQQDDAlsb2NhbGhvc3QwWTATBgcqhkjOPQIBBggqhkjO
PQMBBwNCAATVXSAk8sZatZwWJQsad/vC5QvS80XppZatKpVotwIeLdHHI4dzuyID
xPHfiP8Zxdhvdj+sJjfswcM4Y9ADrW0no2MwYTAdBgNVHQ4EFgQUB3Z/y6He8ONB
0gBlEhFTOo+/OEowDwYDVR0TAQH/BAUwAwEB/zAaBgNVHREEEzARgglsb2NhbGhv
c3SHBH8AAAEwEwYDVR0lBAwwCgYIKwYBBQUHAwEwCgYIKoZIzj0EAwIDRwAwRAIg
arKQByl651yMj352pon1xPIyzoMjEiBFViFmgKNmb3UCIFAPWSw+CIawChP5G4iT
/6QC5Y5WEnPv6mKGqJh2Cqkd
-----END CERTIFICATE-----
''';
// Protects nothing.
const certificateKey = '''
-----BEGIN PRIVATE KEY-----
MIGHAgEAMBMGByqGSM49AgEGCCqGSM49AwEHBG0wawIBAQQgMQVdtXsG52cNqtz3
hrqvxZtAv/NXUyeReqkIDU4rIzihRANCAATVXSAk8sZatZwWJQsad/vC5QvS80Xp
pZatKpVotwIeLdHHI4dzuyIDxPHfiP8Zxdhvdj+sJjfswcM4Y9ADrW0n
-----END PRIVATE KEY-----
''';
