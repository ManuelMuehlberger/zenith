import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/cloud_app.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/sign_in.dart';

void main() {
  const app = CloudApp(
    client: '12-ab.apps.example',
    scopes: ['files', 'offline_access'],
    signIn: 'https://accounts.example/auth',
    token: 'https://accounts.example/token',
    api: 'https://api.example/',
  );
  final redirect = googleRedirect(app.client);

  test('the page gets what the app is, and nothing secret', () {
    final visit = SignIn(app, redirect);
    expect(redirect, 'example.apps.12-ab:/oauth2redirect');
    expect(visit.page.host, 'accounts.example');
    final sent = visit.page.queryParameters;
    expect(sent['client_id'], app.client);
    expect(sent['redirect_uri'], redirect);
    expect(sent['scope'], 'files offline_access');
    expect(sent['code_challenge_method'], 'S256');
    expect('${visit.page}', isNot(contains(visit.verifier)));
    expect(visit.verifier, hasLength(43));
    expect(sent['code_challenge'], hasLength(43));

    final other = SignIn(app, redirect);
    expect(other.verifier, isNot(visit.verifier));
    expect(other.page.queryParameters['state'], isNot(sent['state']));
  });

  test('Microsoft leads back by the id alone', () {
    // android/app/build.gradle.kts makes the same out of the id.
    expect(oneDriveRedirect('0a-1b'), 'msal0a-1b://auth');
    final visit = SignIn(app, oneDriveRedirect('0a-1b'));
    final state = visit.page.queryParameters['state']!;
    expect(
      visit.codeIn(Uri.parse('msal0a-1b://auth/?code=c&state=$state')),
      'c',
    );
  });

  test('takes a code only for its own question', () {
    final visit = SignIn(app, redirect);
    final state = visit.page.queryParameters['state']!;
    String? read(Map<String, String> said) =>
        visit.codeIn(Uri.parse(redirect).replace(queryParameters: said));
    expect(read({'code': 'c', 'state': state}), 'c');
    expect(read({'error': 'access_denied', 'state': state}), isNull);
    for (final (said, problem) in [
      ({'code': 'c'}, PlaceProblem.strange),
      ({'code': 'c', 'state': 'other'}, PlaceProblem.strange),
      ({'state': state}, PlaceProblem.strange),
      ({'code': '', 'state': state}, PlaceProblem.strange),
      ({'error': 'server_error', 'state': state}, PlaceProblem.offline),
      (
        {'error': 'unauthorized_client', 'state': state},
        PlaceProblem.unsupported,
      ),
    ]) {
      expect(
        () => read(said),
        throwsA(isA<PlaceError>().having((it) => it.problem, '', problem)),
      );
    }
  });
}
