import '../../domain/wording.dart';

/// Words and dates of the history pages that the shared wording does not have.
const moodWords = ['Bad', 'Not great', 'Okay', 'Good', 'Great'];

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// The year only for past years, as everywhere.
String _year(DateTime day, DateTime today) =>
    day.year < today.year ? ' ${day.year}' : '';

/// `December`, or `December 2025`.
String monthTitle(DateTime month, DateTime today) =>
    '${_months[month.month - 1]}${_year(month, today)}';

/// `Wed 2 December`, what a day of the calendar is called.
String calendarDayText(DateTime day, DateTime today) =>
    '${_weekdays[day.weekday - 1].substring(0, 3)} ${day.day} '
    '${monthTitle(day, today)}';

/// `Wednesday 16 December`
String longDayText(DateTime day, DateTime today) =>
    '${_weekdays[day.weekday - 1]} ${day.day} ${monthTitle(day, today)}';

/// `17:40`
String timeOfDayText(DateTime time) =>
    '${'${time.hour}'.padLeft(2, '0')}:${'${time.minute}'.padLeft(2, '0')}';

/// `9 Dec`: always a date, also for yesterday.
String dateText(DateTime day, DateTime today) {
  // Seen from a later year the wording gives the date with its year.
  final parts = dayText(day, DateTime(day.year + 1, 6)).split(' ');
  return '${parts[0]} ${parts[1]}${_year(day, today)}';
}

/// `7 to 13 Dec`, `30 Nov to 6 Dec`, the week that starts on [monday].
String weekSpanText(DateTime monday, DateTime today) {
  final sunday = DateTime(monday.year, monday.month, monday.day + 6);
  final from = monday.month == sunday.month
      ? '${monday.day}'
      : dateText(monday, today);
  return '$from to ${dateText(sunday, today)}';
}
