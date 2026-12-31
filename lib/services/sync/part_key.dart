import 'sync_schema.dart';

/// The key of a part: words with a slash between them, such as
/// `plan/<id>/name`.
// policy: allow-public-api how parts are named.
String partKey(List<String> words) => words.map(_escape).join('/');

// policy: allow-public-api the words that [partKey] was made of.
List<String> wordsOf(String key) => [
  for (final word in key.split('/')) _unescape(word),
];

String _escape(String word) => word.contains('/') || word.contains('%')
    ? word.replaceAll('%', '%25').replaceAll('/', '%2F')
    : word;

String _unescape(String word) => word.contains('%')
    ? word.replaceAll('%2F', '/').replaceAll('%25', '%')
    : word;

/// The first two words, which name the row a part is of.
// policy: allow-public-api what belongs together is shown together.
String rootOf(String key) {
  final end = key.indexOf('/', key.indexOf('/') + 1);
  return end < 0 ? key : key.substring(0, end);
}

String kindOf(String key) => key.substring(0, key.indexOf('/'));

String lifeOf(String root) => '$root/$lifePart';

String orderKey(String list) => '$orderKind/$list';

/// The lists that have an order.
const foldersList = 'folders';
String plansList(String? folder) => partKey(['plans', folder ?? '']);
String entriesList(String root) => 'entries/$root';
