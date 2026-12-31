import 'stamp.dart';

/// The name of a file that holds the whole book of a phone. Nobody else can
/// have it, so no file is ever written twice. The names of one writer sort by
/// their age.
// policy: allow-public-api how the files in a place are named.
final class StateName {
  StateName._(this.text, this.book, this.writer, this.time);

  /// Null for the name of any other file.
  static StateName? parse(String text) {
    final words = text.split('.');
    if (words case [
      'state',
      final book,
      final writer,
      final time,
      _,
      'zen',
    ] when text == text.toLowerCase() && _form.hasMatch(text)) {
      return StateName._(text, book, writer, time);
    }
    return null;
  }

  // policy: allow-public-api the only way to a new name.
  static StateName of({
    required String book,
    required String stamp,
    required String random,
  }) {
    final writer = Stamp.writerOf(stamp);
    final time = Stamp.timeOf(stamp);
    return StateName.parse('state.$book.$writer.$time.$random.zen')!;
  }

  static final _form = RegExp(
    r'^state\.[0-9a-z]{16}\.[0-9a-z]{16}\.'
    r'[0-9a-z]{9}-[0-9a-z]{4}\.[0-9a-z]{16}\.zen$',
  );

  final String text;
  final String book;
  final String writer;

  /// Sorts by age, as far as the clocks of the phones are right.
  final String time;
}
