import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/exercise_aliases.dart';

import '../helpers/bundled_slugs.dart';

void main() {
  test('other names belong to exercises that exist', () {
    expect(otherNames.keys.toSet().difference(bundledSlugs()), isEmpty);
  });

  test('all is lower case, as the search compares it', () {
    for (final text in [
      ...shortForms.keys,
      ...shortForms.values,
      ...otherNames.values,
    ]) {
      expect(text, text.toLowerCase());
    }
  });

  test('a word is replaced only when it is a short form', () {
    expect(fullFormOf('rdl'), 'romanian deadlift');
    expect(fullFormOf('squat'), 'squat');
  });

  test('an exercise without another name has none', () {
    expect(otherNamesOf('rowing-machine'), contains('ergometer'));
    expect(otherNamesOf('unknown'), isEmpty);
  });
}
