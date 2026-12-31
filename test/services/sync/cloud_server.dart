import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// What each cloud on this computer has in common: a server for tokens, and
/// answers that a test can give itself. Nothing is asked outside.
abstract class CloudServer {
  static const client = 'test-client.apps.example';

  late final HttpServer _server;

  Future<void> start() async {
    HttpOverrides.global = null;
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server.listen(_answer);
  }

  Future<void> stop() => _server.close(force: true);

  String get address => 'http://127.0.0.1:${_server.port}';

  /// Every request, as `METHOD path?query`.
  final requests = <String>[];

  /// The tokens that were seen in headers.
  final seen = <String?>[];

  /// What is asked of the token server.
  final asked = <Map<String, String>>[];

  /// Answers a request itself and returns true, or leaves it to the server.
  Future<bool> Function(HttpRequest request)? instead;

  /// The last refresh token. Null after the right was taken away. The ones
  /// before are taken as well, as at Microsoft.
  String? get refresh => _refresh.lastOrNull;
  final _refresh = ['refresh-1'];

  /// Whether each use of a refresh token gives another one.
  bool isRotating = false;

  /// The one access token that is taken.
  String? access;
  var _count = 0;

  /// The code of the page where a person signs in.
  String code = 'code-1';

  /// What the person allowed.
  late String scope;

  /// The access token runs out.
  void expire() => access = null;

  void revoke() {
    access = null;
    _refresh.clear();
  }

  /// The person allows it, maybe again.
  void signIn() {
    if (_refresh.isEmpty) _renew();
  }

  void _renew() => _refresh.add('refresh-${++_count}');

  /// Another access token.
  String give() => access = 'access-${++_count}';

  Future<void> _answer(HttpRequest request) async {
    requests.add('${request.method} ${request.uri}');
    seen.add(request.headers.value('authorization'));
    try {
      if (await instead?.call(request) ?? false) return;
      final body = await request.fold(
        BytesBuilder(),
        (all, piece) => all..add(piece),
      );
      final bytes = body.takeBytes();
      if (request.uri.path == '/token') {
        _giveToken(request.response, Uri.splitQueryString(utf8.decode(bytes)));
      } else if (!isOpen(request.uri) &&
          (access == null ||
              request.headers.value('authorization') != 'Bearer $access')) {
        say(request.response, 401, refusal);
      } else {
        serve(request, bytes);
      }
      await request.response.close();
    } on IOException {
      // The other side left.
    }
  }

  void _giveToken(HttpResponse response, Map<String, String> asked) {
    this.asked.add(asked);
    final isRight = switch (asked['grant_type']) {
      'authorization_code' =>
        asked['code'] == code && (asked['code_verifier'] ?? '').length >= 43,
      'refresh_token' => _refresh.contains(asked['refresh_token']),
      _ => false,
    };
    if (asked['client_id'] != client || asked.containsKey('client_secret')) {
      return say(response, 401, {'error': 'invalid_client'});
    }
    if (!isRight) return say(response, 400, {'error': 'invalid_grant'});
    give();
    final isNew = asked['grant_type'] == 'authorization_code';
    if (isNew || isRotating) _renew();
    say(response, 200, {
      'access_token': access,
      'expires_in': 3599,
      'token_type': 'Bearer',
      'scope': scope,
      if (isNew || isRotating) 'refresh_token': refresh,
    });
  }

  static void say(HttpResponse response, int status, Object json) => response
    ..statusCode = status
    ..headers.contentType = ContentType.json
    ..write(jsonEncode(json));

  /// What a call with a token that is not taken gets.
  Object get refusal;

  /// Whether an address needs no token.
  bool isOpen(Uri uri) => false;

  void serve(HttpRequest request, Uint8List body);
}
