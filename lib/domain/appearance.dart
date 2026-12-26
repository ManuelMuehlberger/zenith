/// Whether the app is light or dark. The names are stored.
enum Appearance {
  automatic('Automatic', 'Same as the phone'),
  light('Light', 'Light'),
  dark('Dark', 'Dark');

  const Appearance(this.label, this.choice);

  /// The one stored as [name]. Without a known name the phone decides.
  static Appearance named(String? name) =>
      values.asNameMap()[name] ?? Appearance.automatic;

  /// What the setting shows as its value.
  final String label;

  /// What the list of choices calls it.
  final String choice;
}
