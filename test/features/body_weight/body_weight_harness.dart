import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/calculations_overview.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/body_weight/entry_card.dart';

import '../../helpers/redesign_checks.dart';

/// Body weights in memory, with a clock, a count of reads and a save that can
/// wait or fail.
class WeightBook extends ChangeNotifier
    implements ProfileStore, InsightsReader {
  WeightBook({
    List<BodyWeightEntry> entries = const [],
    this.unit = WeightUnit.kg,
  }) : entries = [...entries];

  final List<BodyWeightEntry> entries;
  WeightUnit unit;
  DateTime today = DateTime(2026, 12, 22, 18);
  final saved = <double>[];
  Completer<void>? gate;
  var fails = false;
  var reads = 0;

  late final stores = () {
    final sample = SampleStores(now: () => today);
    return AppStores(
      profile: this,
      exercises: sample.exercises,
      plans: sample.plans,
      session: sample.session,
      history: sample.history,
      insights: this,
      backup: sample.backup,
      phone: sample.phone,
      now: () => today,
    );
  }();

  @override
  Profile get profile => Profile(name: 'Alex', unit: unit);

  @override
  BodyWeightReport bodyWeight(Timeframe frame) {
    reads++;
    return bodyWeightReport(entries, today: today, frame: frame);
  }

  @override
  Future<void> saveBodyWeight(double kg) async {
    saved.add(kg);
    await gate?.future;
    if (fails) throw StateError('no room');
    final day = DateTime(today.year, today.month, today.day);
    entries
      ..removeWhere((entry) => entry.date == day)
      ..add(BodyWeightEntry(date: day, kg: kg));
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// [count] days in a row, the last one [ago] days back.
List<BodyWeightEntry> days(int count, {int ago = 2, double kg = 78.4}) => [
  for (var i = 0; i < count; i++)
    BodyWeightEntry(
      date: DateTime(2026, 12, 22 - ago - (count - 1 - i)),
      kg: kg - (count - 1 - i) % 7 / 10,
    ),
];

Future<WeightBook> pumpBook(
  WidgetTester tester,
  Widget page, {
  WeightBook? book,
  Size size = referenceSize,
  double textScale = 1,
  bool calm = false,
}) async {
  final used = book ?? WeightBook(entries: days(3));
  await pumpZ(
    tester,
    page,
    stores: used.stores,
    size: size,
    textScale: textScale,
    calm: calm,
  );
  await tester.pumpAndSettle();
  return used;
}

/// The large number above the ruler.
Finder onRuler(String text) =>
    find.descendant(of: find.byType(EntryCard), matching: find.text(text));

Future<void> tapLabel(WidgetTester tester, Pattern label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
}
