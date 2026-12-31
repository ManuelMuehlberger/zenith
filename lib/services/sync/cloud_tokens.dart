import 'dart:convert';
import 'dart:io';

import 'cloud_app.dart';
import 'place.dart';
import 'place_http.dart';

/// Gives out what a cloud wants to see with every call. It is only ever in
/// memory.
// policy: allow-public-api from a server, or from the phone.
abstract interface class AccessTokens {
  /// Another one than the [refused] one, which the cloud does not take any more.
  Future<String> token({String? refused});
}

/// What a cloud gives when a person signs in, and for a refresh token. The latter
/// is null where the phone keeps it itself, or where the one from before stays.
// policy: allow-public-api what a token server answers.
typedef GivenTokens = ({String access, String? refresh});

/// Changes codes and refresh tokens for access tokens, as an app that has no
/// secret: https://datatracker.ietf.org/doc/html/rfc8252
// policy: allow-public-api the one caller of the token servers.
final class TokenServer {
  TokenServer(this.app, {PlaceHttp? http}) : _http = http ?? PlaceHttp();

  final CloudApp app;
  final PlaceHttp _http;

  /// The end of signing in, see `SignIn`.
  Future<GivenTokens> change({
    required String code,
    required String verifier,
    required String redirect,
  }) async {
    final given = await _ask({
      'grant_type': 'authorization_code',
      'code': code,
      'code_verifier': verifier,
      'redirect_uri': redirect,
    });
    if (given.refresh == null) throw const PlaceError(PlaceProblem.strange);
    return given;
  }

  Future<GivenTokens> refresh(String refresh) =>
      _ask({'grant_type': 'refresh_token', 'refresh_token': refresh});

  Future<GivenTokens> _ask(Map<String, String> asked) async {
    final answer = await _http.call(
      'POST',
      Uri.parse(app.token),
      headers: {
        HttpHeaders.contentTypeHeader: 'application/x-www-form-urlencoded',
      },
      body: utf8.encode(
        Uri(queryParameters: {'client_id': app.client, ...asked}).query,
      ),
    );
    final json = readJson(answer);
    if (answer.status != HttpStatus.ok) throw _problemOf(answer.status, json);
    final access = json['access_token'];
    final refresh = json['refresh_token'];
    if (access is! String || access.isEmpty || refresh is! String?) {
      throw const PlaceError(PlaceProblem.strange);
    }
    // A person can take the tick away on the page of Google.
    if (json['scope'] case final String given when !_isAllowed(given)) {
      throw const PlaceError(PlaceProblem.refused);
    }
    return (access: access, refresh: refresh);
  }

  /// Microsoft can write a right with the address of its server before it.
  bool _isAllowed(String given) {
    final needed = app.scopes.first;
    return given
        .split(' ')
        .any((one) => one == needed || one.endsWith('/$needed'));
  }

  /// `invalid_grant` is a person who took the right away, a new password, or a
  /// token that was not used for too long.
  static PlaceError _problemOf(int status, Map<String, Object?> json) =>
      PlaceError(switch (json['error']) {
        'invalid_grant' ||
        'interaction_required' ||
        'consent_required' ||
        'login_required' ||
        'access_denied' => PlaceProblem.refused,
        // The build has a wrong id, or the app was taken away there.
        'invalid_client' || 'unauthorized_client' => PlaceProblem.unsupported,
        'temporarily_unavailable' || 'server_error' => PlaceProblem.offline,
        _ when status == HttpStatus.tooManyRequests || status >= 500 =>
          PlaceProblem.offline,
        _ => PlaceProblem.strange,
      });
}

/// The object in an answer. That of a server that is down is often a page, and
/// then there is nothing in it.
// policy: allow-public-api for all that talk to a cloud.
Map<String, Object?> readJson(PlaceAnswer answer) {
  try {
    final read = jsonDecode(utf8.decode(answer.bytes));
    if (read is Map<String, Object?>) return read;
  } on FormatException {
    // Below.
  }
  if (answer.status >= 300) return const {};
  throw const PlaceError(PlaceProblem.strange);
}

/// The one token of a person who signed in just now.
// policy: allow-public-api for the first look at an account.
final class FirstToken implements AccessTokens {
  const FirstToken(this._access);
  final String _access;

  @override
  Future<String> token({String? refused}) async =>
      refused == null ? _access : throw const PlaceError(PlaceProblem.refused);
}

/// Tokens that are had with a refresh token.
// policy: allow-public-api what a worker uses.
final class RefreshedTokens implements AccessTokens {
  RefreshedTokens(this._server, this._refresh, {String? access, this.onRenewed})
    : _access = access;

  final TokenServer _server;
  String _refresh;
  String? _access;

  /// The cloud gave another refresh token, to be used from now on.
  final Future<void> Function(String refresh)? onRenewed;

  @override
  Future<String> token({String? refused}) async {
    if (_access case final access? when access != refused) return access;
    final given = await _server.refresh(_refresh);
    if (given.refresh case final next? when next != _refresh) {
      _refresh = next;
      await onRenewed?.call(next);
    }
    return _access = given.access;
  }
}
