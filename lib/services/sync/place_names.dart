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
