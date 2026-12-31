import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'place.dart';
import 'state_file.dart';
import 'webdav_address.dart';
import 'webdav_listing.dart';

/// How long a server may take.
// policy: allow-public-api shorter in the tests.
final class WebDavPatience {
  const WebDavPatience({
    this.connect = const Duration(seconds: 15),
    this.silence = const Duration(seconds: 30),
    this.call = const Duration(minutes: 5),
  });

  final Duration connect;

  /// Until an answer begins, and between two pieces of it.
  final Duration silence;

  /// For all of one call.
  final Duration call;
}

typedef _Answer = ({
  int status,
  ContentType? type,
  Uint8List bytes,
  bool takesPassword,
});

/// A folder on a WebDAV server, such as Nextcloud. Nothing that the server says
/// is trusted: it only gives names, sizes and bytes, and the password goes
/// nowhere but to the server that the person entered.
// policy: allow-public-api one kind of place.
final class WebDavPlace implements Place {
  WebDavPlace(
    this._address, {
    required String name,
    required String password,
    WebDavPatience patience = const WebDavPatience(),
    int mostBytes = StateFile.mostBytes,
    Future<List<InternetAddress>> Function(String host) lookUp =
        InternetAddress.lookup,
  }) : _patience = patience,
       _lookUp = lookUp,
       _mostBytes = mostBytes,
       _login = 'Basic ${base64Encode(utf8.encode('$name:$password'))}' {
    _client
      ..connectionTimeout = patience.connect
      ..idleTimeout = patience.connect
      ..userAgent = 'Zenith';
    if (_address.isOpen) _client.connectionFactory = _connectNear;
  }

  final WebDavAddress _address;
  final WebDavPatience _patience;
  final int _mostBytes;
  final Future<List<InternetAddress>> Function(String host) _lookUp;
  final String _login;
  final _client = HttpClient();

  static const _mostRedirects = 3;

  /// Sent in a moment, so what follows is waiting for the server.
  static const _small = 64 * 1024;
  static const _mostListed = 16 * 1024 * 1024;
  static const _question =
      '<?xml version="1.0" encoding="utf-8"?>'
      '<propfind xmlns="DAV:"><prop><resourcetype/><getcontentlength/></prop>'
      '</propfind>';

  /// A name of the own network can lead somewhere else in another one. The
  /// password must not go there without encryption.
  Future<ConnectionTask<Socket>> _connectNear(
    Uri uri,
    String? proxyHost,
    int? proxyPort,
  ) async {
    final found = await _lookUp(uri.host);
    final near = found.where(WebDavAddress.isNear).firstOrNull;
    if (near == null) throw const PlaceError(PlaceProblem.notSafe);
    return Socket.startConnect(near, uri.port);
  }

  // policy: allow-public-api called when the place is no longer used.
  void close() => _client.close(force: true);

  @override
  Future<List<PlaceFile>> list() async {
    final answer = await _call(
      'PROPFIND',
      _address.folder,
      headers: {
        'depth': '1',
        HttpHeaders.contentTypeHeader: 'application/xml; charset=utf-8',
      },
      body: utf8.encode(_question),
      most: _mostListed,
    );
    if (answer.status == HttpStatus.notFound) {
      await _makeFolder();
      return const [];
    }
    if (answer.status != HttpStatus.multiStatus) throw _problemOf(answer);
    try {
      return readWebDavListing(utf8.decode(answer.bytes, allowMalformed: true));
    } on FormatException {
      throw const PlaceError(PlaceProblem.strange);
    }
  }

  Future<void> _makeFolder() async {
    final answer = await _call('MKCOL', _address.folder);
    switch (answer.status) {
      // Or another phone was faster.
      case HttpStatus.created || HttpStatus.methodNotAllowed:
        return;
      // The folder around it is not there.
      case HttpStatus.notFound || HttpStatus.conflict:
        throw const PlaceError(PlaceProblem.gone);
      default:
        throw _problemOf(answer);
    }
  }

  @override
  Future<Uint8List> read(String name) async {
    final answer = await _call('GET', _uriOf(name), most: _mostBytes);
    if (answer.status == HttpStatus.notFound ||
        answer.status == HttpStatus.gone) {
      throw const PlaceError(PlaceProblem.gone);
    }
    if (answer.status != HttpStatus.ok ||
        answer.type?.mimeType == ContentType.html.mimeType) {
      throw _problemOf(answer);
    }
    return answer.bytes;
  }

  @override
  Future<void> write(String name, Uint8List content) async {
    final answer = await _call(
      'PUT',
      _uriOf(name),
      headers: {HttpHeaders.contentTypeHeader: 'application/octet-stream'},
      body: content,
    );
    // 200 as well, as some servers say it. What counts is reading it back.
    const done = {HttpStatus.ok, HttpStatus.created, HttpStatus.noContent};
    if (!done.contains(answer.status)) throw _problemOf(answer);
  }

  @override
  Future<void> delete(String name) async {
    final answer = await _call('DELETE', _uriOf(name));
    const done = {
      HttpStatus.ok,
      HttpStatus.accepted,
      HttpStatus.noContent,
      HttpStatus.notFound,
      HttpStatus.gone,
    };
    if (!done.contains(answer.status)) throw _problemOf(answer);
  }

  Uri _uriOf(String name) {
    if (!isPlainName(name)) throw const PlaceError(PlaceProblem.strange);
    return _address.folder.resolve(name);
  }

  static PlaceError _problemOf(_Answer answer) =>
      PlaceError(switch (answer.status) {
        HttpStatus.unauthorized when !answer.takesPassword =>
          PlaceProblem.unsupported,
        HttpStatus.unauthorized || HttpStatus.forbidden => PlaceProblem.refused,
        HttpStatus.insufficientStorage ||
        HttpStatus.requestEntityTooLarge => PlaceProblem.full,
        HttpStatus.requestTimeout ||
        HttpStatus.locked ||
        HttpStatus.tooManyRequests ||
        HttpStatus.internalServerError ||
        HttpStatus.badGateway ||
        HttpStatus.serviceUnavailable ||
        HttpStatus.gatewayTimeout => PlaceProblem.offline,
        _ => PlaceProblem.strange,
      });

  Future<_Answer> _call(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    List<int> body = const [],
    int most = _small,
  }) async {
    HttpClientRequest? open;
    Future<_Answer> go() async {
      var target = uri;
      for (var i = 0; i <= _mostRedirects; i++) {
        final request = open = await _client.openUrl(method, target);
        request
          ..followRedirects = false
          ..contentLength = body.length;
        headers.forEach(request.headers.set);
        request.headers
          ..set(HttpHeaders.authorizationHeader, _login)
          ..set(HttpHeaders.acceptEncodingHeader, 'identity');
        if (body.isNotEmpty) request.add(body);
        final response = await request.close().timeout(
          body.length <= _small ? _patience.silence : _patience.call,
        );
        final next = _redirectOf(response, target);
        if (next == null) return _read(response, most);
        target = next;
        _leave(response);
      }
      throw const PlaceError(PlaceProblem.strange);
    }

    try {
      return await go().timeout(_patience.call);
    } on TlsException catch (error) {
      open?.abort();
      // Also a connection that breaks off early ends here.
      throw PlaceError(
        '$error'.contains('CERTIFICATE_VERIFY_FAILED')
            ? PlaceProblem.notSafe
            : PlaceProblem.offline,
      );
    } on IOException {
      open?.abort();
      throw const PlaceError(PlaceProblem.offline);
    } on TimeoutException {
      open?.abort();
      throw const PlaceError(PlaceProblem.offline);
    }
  }

  /// Where to go on, or null if this is the answer. The password only goes to
  /// the same server on the same way.
  static Uri? _redirectOf(HttpClientResponse response, Uri from) {
    const moved = {
      HttpStatus.movedPermanently,
      HttpStatus.found,
      HttpStatus.temporaryRedirect,
      HttpStatus.permanentRedirect,
    };
    if (!moved.contains(response.statusCode)) return null;
    final to = Uri.tryParse(
      response.headers.value(HttpHeaders.locationHeader) ?? '',
    );
    if (to == null) throw const PlaceError(PlaceProblem.strange);
    final next = from.resolveUri(to);
    if (next.scheme != from.scheme ||
        next.host != from.host ||
        next.port != from.port ||
        next.userInfo.isNotEmpty) {
      throw const PlaceError(PlaceProblem.strange);
    }
    return next;
  }

  /// The rest of the answer is not wanted, whatever is in it.
  static void _leave(HttpClientResponse response) =>
      response.listen(null, onError: (_) {}).cancel().ignore();

  Future<_Answer> _read(HttpClientResponse response, int most) async {
    final encoding = response.headers.value(HttpHeaders.contentEncodingHeader);
    final isPacked = encoding != null && encoding.toLowerCase() != 'identity';
    final isGood = response.statusCode < 300;
    if (isGood && (isPacked || response.contentLength > most)) {
      _leave(response);
      throw const PlaceError(PlaceProblem.strange);
    }
    final bytes = BytesBuilder(copy: false);
    await for (final piece in response.timeout(_patience.silence)) {
      bytes.add(piece);
      if (bytes.length <= (isGood ? most : _small)) continue;
      // Leaving the loop ends the connection.
      if (isGood) throw const PlaceError(PlaceProblem.strange);
      break;
    }
    return (
      status: response.statusCode,
      type: response.headers.contentType,
      bytes: isGood ? bytes.takeBytes() : Uint8List(0),
      takesPassword: _takesPassword(
        response.headers[HttpHeaders.wwwAuthenticateHeader],
      ),
    );
  }

  static final _quoted = RegExp(r'"(?:[^"\\]|\\.)*"');
  static final _basic = RegExp(r'(?:^|,)\s*basic\b', caseSensitive: false);

  /// Whether the server names the one way in which Zenith sends the password. A
  /// server that names none is asked again with another password.
  static bool _takesPassword(List<String>? ways) =>
      ways == null ||
      ways.any((way) => _basic.hasMatch(way.replaceAll(_quoted, '""')));
}
