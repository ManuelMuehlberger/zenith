import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/set_drafts.dart';

const _planned = SetEntry.strength(reps: 8, kg: 40);
const _turned = SetEntry.strength(reps: 8, kg: 45);

SessionSet _set({SetEntry planned = _planned, SetEntry? logged}) =>
    SessionSet(id: 'set', planned: planned, logged: logged);

void main() {
  test('holds while the set stays as it was', () {
    final drafts = SetDrafts()..keep(_set(), _turned);

    expect(drafts.of(_set()), _turned);
    expect(drafts.of(_set(planned: _turned)), isNull);
    expect(drafts.of(_set(logged: _planned)), isNull);
  });

  test('is forgotten, dropped or cleared', () {
    final drafts = SetDrafts();
    for (final forget in [
      () => drafts.keep(_set(), null),
      () => drafts.drop([_set()]),
      drafts.clear,
    ]) {
      drafts.keep(_set(), _turned);
      forget();
      expect(drafts.of(_set()), isNull);
    }
  });

  test('those of open sets are taken up again after a restart', () {
    final kept = (SetDrafts()..keep(_set(), _turned)).toJson();
    SetDrafts restored(SessionSet set) => SetDrafts()..restore(kept, [set]);

    expect(restored(_set()).of(_set())?.kg, 45);
    expect(restored(_set(planned: _turned)).toJson(), isEmpty);
    expect(restored(_set(logged: _planned)).toJson(), isEmpty);
    final correction = SetDrafts()..keep(_set(logged: _planned), _turned);
    expect(correction.toJson(), isEmpty);
  });
}
