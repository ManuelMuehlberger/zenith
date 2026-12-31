import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'place.dart';
import 'place_http.dart';
import 'state_file.dart';
import 'webdav_address.dart';
import 'webdav_listing.dart';

/// A folder on a WebDAV server, such as Nextcloud. Nothing that the server says
/// is trusted: it only gives names, sizes and bytes, and the password goes
/// nowhere but to the server that the person entered.
// policy: allow-public-api one kind of place.
final class WebDavPlace implements Place {
  WebDavPlace(
    this._address, {
    required String name,
    required String password,
    PlacePatience patience = const PlacePatience(),
    int mostBytes = StateFile.mostBytes,
    Future<List<InternetAddress>> Function(String host) lookUp =
        InternetAddress.lookup,
  }) : _http = PlaceHttp(patience: patience),
       _lookUp = lookUp,
       _mostBytes = mostBytes,
       _login = 'Basic ${base64Encode(utf8.encode('$name:$password'))}' {
    if (_address.isOpen) _http.client.connectionFactory = _connectNear;
  }

  final WebDavAddress _address;
  final PlaceHttp _http;
  final int _mostBytes;
  final Future<List<InternetAddress>> Function(String host) _lookUp;
  final String _login;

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
  void close() => _http.close();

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
        answer.headers.contentType?.mimeType == ContentType.html.mimeType) {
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

  static PlaceError _problemOf(PlaceAnswer answer) =>
      PlaceError(switch (answer.status) {
        HttpStatus.unauthorized
            when !_takesPassword(
              answer.headers[HttpHeaders.wwwAuthenticateHeader],
            ) =>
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

  Future<PlaceAnswer> _call(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    List<int> body = const [],
    int? most,
  }) {
    final sent = {...headers, HttpHeaders.authorizationHeader: _login};
    // The password only goes to the same server on the same way.
    Map<String, String>? onward(Uri from, Uri to) =>
        to.scheme == from.scheme && to.host == from.host && to.port == from.port
        ? sent
        : null;
    return most == null
        ? _http.call(method, uri, headers: sent, body: body, onward: onward)
        : _http.call(
            method,
            uri,
            headers: sent,
            body: body,
            most: most,
            onward: onward,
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
