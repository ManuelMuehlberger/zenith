import '../../domain/wording.dart';

/// `7 to 13 Dec`, `30 Nov to 6 Dec`, the week that starts on [monday].
String weekSpanText(DateTime monday, DateTime today) => dateSpanText(
  monday,
  DateTime(monday.year, monday.month, monday.day + 6),
  today,
);
