import 'dart:io';

import '../../domain/auto_backup.dart';
import 'cloud_app.dart';
import 'cloud_tokens.dart';
import 'phone_google.dart';
import 'sign_in.dart';
import 'sign_in_page.dart';

/// Lets a person sign in to a cloud, in the way that this phone has for it.
// policy: allow-public-api the one way to an account.
final class CloudSignIn {
  const CloudSignIn({this.apps = const CloudApps(), this.page, this.google});

  factory CloudSignIn.ofPhone() => CloudSignIn(
    page: Platform.isIOS || Platform.isAndroid
        ? const SignInPageService()
        : null,
    google: Platform.isAndroid ? const PhoneGoogleService() : null,
  );

  final CloudApps apps;

  /// Null on a phone that has no way back from a page to the app.
  final SignInPage? page;

  /// Null on a phone that knows no Google accounts itself.
  final PhoneGoogle? google;

  /// What can be used on this phone with this build.
  List<BackupPlace> get places => [
    if (apps.google.isKnown && (google != null || page != null))
      BackupPlace.googleDrive,
    if (apps.microsoft.isKnown && page != null) BackupPlace.oneDrive,
  ];

  /// Null if the person gave up.
  Future<GivenTokens?> to(BackupPlace place) => switch (place) {
    BackupPlace.googleDrive => _google(),
    BackupPlace.oneDrive => _onPage(
      apps.microsoft,
      oneDriveRedirect(apps.microsoft.client),
    ),
    BackupPlace.server ||
    BackupPlace.folder => throw ArgumentError('no account'),
  };

  Future<GivenTokens?> _google() async {
    final app = apps.google;
    if (google case final phone?) {
      final access = await phone.ask(app.scopes.first);
      return access == null ? null : (access: access, refresh: null);
    }
    return _onPage(app, googleRedirect(app.client));
  }

  Future<GivenTokens?> _onPage(CloudApp app, String redirect) async {
    final visit = SignIn(app, redirect);
    final answer = await page!.open(
      visit.page,
      scheme: Uri.parse(redirect).scheme,
    );
    final code = answer == null ? null : visit.codeIn(answer);
    return code == null
        ? null
        : TokenServer(
            app,
          ).change(code: code, verifier: visit.verifier, redirect: redirect);
  }
}
