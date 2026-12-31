/// What a cloud knows this app as, and where it is called. The ids are no
/// secrets, but belong to who builds the app, so they come from the build:
///
///     --dart-define=GOOGLE_DRIVE_CLIENT=…
///     --dart-define=ONEDRIVE_CLIENT=…
///
/// Without one the place is not offered. How to get them is in `docs/sync.md`.
// policy: allow-public-api another one in the tests.
final class CloudApp {
  const CloudApp({
    required this.client,
    required this.scopes,
    required this.signIn,
    required this.token,
    required this.api,
  });

  /// The narrowest right that does: only files that this app made itself.
  /// https://developers.google.com/workspace/drive/api/guides/api-specific-auth
  static const google = CloudApp(
    client: String.fromEnvironment('GOOGLE_DRIVE_CLIENT'),
    scopes: ['https://www.googleapis.com/auth/drive.file'],
    signIn: 'https://accounts.google.com/o/oauth2/v2/auth',
    token: 'https://oauth2.googleapis.com/token',
    api: 'https://www.googleapis.com/',
  );

  /// The narrowest right that does: only the own folder. It exists for personal
  /// accounts only. For those of work or school the app would have to ask for all
  /// files, with `Files.ReadWrite` and `common` instead of `consumers`:
  /// https://learn.microsoft.com/en-us/onedrive/developer/rest-api/concepts/permissions_reference
  static const microsoft = CloudApp(
    client: String.fromEnvironment('ONEDRIVE_CLIENT'),
    scopes: ['Files.ReadWrite.AppFolder', 'offline_access'],
    signIn: '$_microsoft/authorize',
    token: '$_microsoft/token',
    api: 'https://graph.microsoft.com/v1.0/',
  );
  static const _microsoft =
      'https://login.microsoftonline.com/consumers/oauth2/v2.0';

  final String client;

  /// The first one is needed for the files.
  final List<String> scopes;

  /// The page where the person signs in.
  final String signIn;

  /// Where a code or a refresh token is changed for an access token.
  final String token;

  /// Ends with a slash.
  final String api;

  bool get isKnown => client.isNotEmpty;

  Uri at(String path, [Map<String, String>? query]) =>
      Uri.parse(api).resolve(path).replace(queryParameters: query);
}

/// All clouds of a build. Plain values, so that they can be sent to a worker.
// policy: allow-public-api others in the tests.
final class CloudApps {
  const CloudApps({
    this.google = CloudApp.google,
    this.microsoft = CloudApp.microsoft,
  });

  final CloudApp google;
  final CloudApp microsoft;
}
