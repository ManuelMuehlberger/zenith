import '../../domain/wording.dart';

/// Words and dates of the history pages that the shared wording does not have.
const moodWords = ['Bad', 'Not great', 'Okay', 'Good', 'Great'];

/// `7 to 13 Dec`, `30 Nov to 6 Dec`, the week that starts on [monday].
String weekSpanText(DateTime monday, DateTime today) => dateSpanText(
  monday,
  DateTime(monday.year, monday.month, monday.day + 6),
  today,
);
