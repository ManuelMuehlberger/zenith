import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/strength/rings_words.dart';

import '../../helpers/rings.dart';

void main() {
  test('writes the headline of each state', () {
    final full = ringWeek(RingWeek.full);
    expect(ringHeadline(full), (
      value: '+1%',
      note: 'against the last 8 weeks',
    ));
    expect(ringHeadline(ringWeek(RingWeek.afterBreak)).value, '−7%');
    expect(ringHeadline(full, Muscle.hamstrings), (
      value: '+6%',
      note: 'Hamstrings, against the last 8 weeks',
    ));
    expect(ringHeadline(full, Muscle.core), (
      value: 'Not trained',
      note: 'Core, last 7 days',
    ));
    expect(ringHeadline(ringFirstWeek()), (
      value: 'Your start',
      note: 'more rings will grow around it',
    ));
    expect(ringHeadline(ringFirstWeek(), Muscle.back).note, 'Back');
    expect(ringHeadline(ringsUntrained()), (
      value: 'Not trained',
      note: 'last 7 days',
    ));
    expect(ringHeadline(ringsOnlyNew()), (
      value: 'New',
      note: 'nothing to compare yet',
    ));
    expect(ringHeadline(ringsWithoutWeight()), (
      value: 'Trained',
      note: 'without weight, last 7 days',
    ));
    expect(ringHeadline(ringsWithoutWeight(), Muscle.core), (
      value: 'Trained',
      note: 'Core, without weight',
    ));
  });

  test('names each muscle for a screen reader', () {
    final jump = ringWeek(RingWeek.jump);
    expect(ringLabel(jump, Muscle.chest), 'Chest, plus 4%, new best');
    expect(ringLabel(jump, Muscle.quads), 'Quads, plus 8%, great jump');
    expect(ringLabel(jump, Muscle.core), 'Core, not trained');
    expect(ringLabel(jump, Muscle.calves), 'Calves, same');
    expect(
      ringLabel(ringWeek(RingWeek.afterBreak), Muscle.biceps),
      'Biceps, minus 7%',
    );
    expect(ringLabel(ringsWithoutWeight(), Muscle.core), 'Core, trained');
    expect(ringLabel(ringFirstWeek(), Muscle.back), 'Back, trained');
  });
}
