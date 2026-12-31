import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'place.dart';

/// How the app is called in the places of a person. Only what is new gets
/// another name if this changes, see "After another name or id" in
/// `docs/sync.md`.
// policy: allow-public-api the one place for the name.
abstract final class PlaceNames {
  /// The folder on a WebDAV server and in Google Drive. On a server it is found
  /// by this name, so a change needs a look for the one before.
  static const folder = 'Zenith';

  /// What the app says about itself to every server.
  static const userAgent = 'Zenith';
}

/// How long a server may take.
// policy: allow-public-api shorter in the tests.
final class PlacePatience {
  const PlacePatience({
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

/// What a server said, whether it was good or not.
// policy: allow-public-api what every kind of server is read from.
typedef PlaceAnswer = ({int status, HttpHeaders headers, Uint8List bytes});

/// The headers to go on with where a server sends the call somewhere else, or
/// null if it must not go there.
// policy: allow-public-api what each kind of place allows.
typedef Onward = Map<String, String>? Function(Uri from, Uri to);

/// Calls a server that is not trusted: every answer has an end, in size and in
/// time, and nothing that was sent goes on to another server by itself. Throws
/// nothing but a [PlaceError].
// policy: allow-public-api what all places on the internet use.
final class PlaceHttp {
  PlaceHttp({this.patience = const PlacePatience()}) {
    client
      ..connectionTimeout = patience.connect
      ..idleTimeout = patience.connect
      ..userAgent = PlaceNames.userAgent;
  }

  final PlacePatience patience;
  final client = HttpClient();

  static const _mostRedirects = 3;

  /// Sent in a moment, so what follows is waiting for the server.
  static const _small = 64 * 1024;

  void close() => client.close(force: true);

  static Map<String, String>? _nowhere(Uri from, Uri to) => null;

  /// [most] is how many bytes a good answer may have. The bytes of another one
  /// are cut.
  Future<PlaceAnswer> call(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    List<int> body = const [],
    int most = _small,
    Onward onward = _nowhere,
  }) async {
    HttpClientRequest? open;
    Future<PlaceAnswer> go() async {
      var target = uri;
      var sent = headers;
      for (var i = 0; i <= _mostRedirects; i++) {
        final request = open = await client.openUrl(method, target);
        request
          ..followRedirects = false
          ..contentLength = body.length;
        sent.forEach(request.headers.set);
        request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
        if (body.isNotEmpty) request.add(body);
        final response = await request.close().timeout(
          body.length <= _small ? patience.silence : patience.call,
        );
        final next = _redirectOf(response, target);
        if (next == null) return _read(response, most);
        sent =
            onward(target, next) ??
            (throw const PlaceError(PlaceProblem.strange));
        target = next;
        _leave(response);
      }
      throw const PlaceError(PlaceProblem.strange);
    }

    try {
      return await go().timeout(patience.call);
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

  /// Where to go on, or null if this is the answer.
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
    if (next.userInfo.isNotEmpty) throw const PlaceError(PlaceProblem.strange);
    return next;
  }

  /// The rest of the answer is not wanted, whatever is in it.
  static void _leave(HttpClientResponse response) =>
      response.listen(null, onError: (_) {}).cancel().ignore();

  Future<PlaceAnswer> _read(HttpClientResponse response, int most) async {
    final encoding = response.headers.value(HttpHeaders.contentEncodingHeader);
    final isPacked = encoding != null && encoding.toLowerCase() != 'identity';
    final isGood = response.statusCode < 300;
    if (isGood && (isPacked || response.contentLength > most)) {
      _leave(response);
      throw const PlaceError(PlaceProblem.strange);
    }
    final bytes = BytesBuilder(copy: false);
    await for (final piece in response.timeout(patience.silence)) {
      bytes.add(piece);
      if (bytes.length <= (isGood ? most : _small)) continue;
      // Leaving the loop ends the connection.
      if (isGood) throw const PlaceError(PlaceProblem.strange);
      break;
    }
    return (
      status: response.statusCode,
      headers: response.headers,
      bytes: bytes.takeBytes(),
    );
  }
}
