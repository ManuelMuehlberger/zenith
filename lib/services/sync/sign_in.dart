import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'cloud_app.dart';
import 'place.dart';

/// One visit to the page where a person signs in to a cloud. The app has no
/// secret, so it proves with PKCE that the code came back to who asked for it:
/// https://datatracker.ietf.org/doc/html/rfc7636
// policy: allow-public-api one is made for each try.
final class SignIn {
  SignIn(this.app, this.redirect) : verifier = _random(), _state = _random();

  final CloudApp app;

  /// Where the page leads in the end. The phone hands it to this app.
  final String redirect;
  final String verifier;
  final String _state;

  static final _dice = Random.secure();

  static String _random() =>
      _text([for (var i = 0; i < 32; i++) _dice.nextInt(256)]);

  static String _text(List<int> bytes) =>
      base64UrlEncode(bytes).replaceAll('=', '');

  Uri get page => Uri.parse(app.signIn).replace(
    queryParameters: {
      'client_id': app.client,
      'redirect_uri': redirect,
      'response_type': 'code',
      'scope': app.scopes.join(' '),
      'state': _state,
      'code_challenge': _text(sha256.convert(ascii.encode(verifier)).bytes),
      'code_challenge_method': 'S256',
      // Else the browser takes the account that it knows, without a word.
      'prompt': 'select_account',
    },
  );

  /// The code that the page answered with. Null if the person said no.
  String? codeIn(Uri answer) {
    final said = answer.queryParameters;
    if (said['state'] != _state) throw const PlaceError(PlaceProblem.strange);
    return switch (said) {
      {'code': final code} when code.isNotEmpty => code,
      {'error': 'access_denied'} => null,
      {'error': 'temporarily_unavailable' || 'server_error'} =>
        throw const PlaceError(PlaceProblem.offline),
      {'error': 'unauthorized_client' || 'invalid_request'} =>
        throw const PlaceError(PlaceProblem.unsupported),
      _ => throw const PlaceError(PlaceProblem.strange),
    };
  }
}

/// Where Google leads on an iPhone: the id of the client from back to front.
/// https://developers.google.com/identity/protocols/oauth2/native-app
// policy: allow-public-api what a sign-in on an iPhone needs.
String googleRedirect(String client) =>
    '${client.split('.').reversed.join('.')}:/oauth2redirect';

/// Where Microsoft leads: the address that it names for apps without a library of
/// its own. It does not change with the name or the id of the app.
/// https://learn.microsoft.com/en-us/entra/identity-platform/scenario-desktop-app-configuration
///
/// On Android `build.gradle.kts` makes the same scheme out of the id.
// policy: allow-public-api what a sign-in to OneDrive needs.
String oneDriveRedirect(String client) => 'msal$client://auth';
