import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/services/sync/cloud_app.dart';
import 'package:zenith/services/sync/cloud_sign_in.dart';
import 'package:zenith/services/sync/place.dart';

import 'cloud_server.dart';
import 'fake_sign_in.dart';
import 'google_server.dart';

void main() {
  late GoogleServer server;
  setUp(() async {
    server = GoogleServer();
    await server.start();
    addTearDown(server.stop);
  });

  test('a cloud is only offered where it can be used', () {
    final page = FakePage(server);
    final google = FakeGoogle(server);
    final apps = CloudApps(google: server.app);
    expect(CloudSignIn(page: page, google: google).places, isEmpty);
    expect(CloudSignIn(apps: apps).places, isEmpty);
    for (final way in [
      CloudSignIn(apps: apps, page: page),
      CloudSignIn(apps: apps, google: google),
    ]) {
      expect(way.places, [BackupPlace.googleDrive]);
    }
    expect(CloudSignIn.ofPhone().places, isEmpty);
    expect(
      () => CloudSignIn(apps: apps).to(BackupPlace.server),
      throwsArgumentError,
    );
  });

  test('an iPhone goes over the page of Google', () async {
    final page = FakePage(server);
    final signIn = CloudSignIn(
      apps: CloudApps(google: server.app),
      page: page,
    );
    final given = (await signIn.to(BackupPlace.googleDrive))!;
    expect(given, (access: server.access, refresh: server.refresh));
    expect(page.scheme, 'example.apps.test-client');
    expect(
      server.asked.single['redirect_uri'],
      '${page.scheme}:/oauth2redirect',
    );
    expect(server.asked.single['client_id'], CloudServer.client);

    page.isClosed = true;
    expect(await signIn.to(BackupPlace.googleDrive), isNull);
    page
      ..isClosed = false
      ..answer = {'code': server.code, 'state': 'of another app'};
    await expectLater(
      signIn.to(BackupPlace.googleDrive),
      throwsA(isA<PlaceError>()),
    );
    expect(server.asked, hasLength(1));
  });

  test('an Android phone signs in itself', () async {
    final google = FakeGoogle(server);
    final signIn = CloudSignIn(
      apps: CloudApps(google: server.app),
      page: FakePage(server),
      google: google,
    );
    final given = (await signIn.to(BackupPlace.googleDrive))!;
    expect(given, (access: server.access, refresh: null));
    expect(google.calls, ['ask ${CloudApp.google.scopes.first}']);
    google.isClosed = true;
    expect(await signIn.to(BackupPlace.googleDrive), isNull);
    expect(server.requests, isEmpty);
  });
}
