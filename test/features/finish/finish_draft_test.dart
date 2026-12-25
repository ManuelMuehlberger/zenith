import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/finish/finish_draft.dart';

void main() {
  test('keeps one draft per running workout', () {
    final session = SampleStores(variant: SampleVariant.running).session;
    final draft = FinishDraft.of(session, 'a')..mood.value = 3;

    expect(FinishDraft.of(session, 'a'), same(draft));
    expect(FinishDraft.of(session, 'b').mood.value, isNull);
  });

  test('what was not changed comes from the page', () {
    final session = SampleStores().session;
    final draft = FinishDraft.of(session, 'a');
    draft.note.text = '  Good  ';

    expect((draft.details(48).minutes, draft.details(48).note), (48, 'Good'));
    draft.minutes.value = 50;
    expect(draft.details(48).minutes, 50);
  });

  test('nothing is kept in the plan to start with', () {
    final draft = FinishDraft.of(SampleStores().session, 'a');

    expect(draft.kept.value, isEmpty);
    expect(draft.allChanges, isFalse);
  });
}
