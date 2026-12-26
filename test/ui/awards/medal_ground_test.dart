import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/awards.dart';
import 'package:zenith/ui/medals.dart';

void main() {
  test('the card of a medal has its colours and the given corner', () {
    final box = medalGround(MedalGround.gold, 20);

    expect(box.gradient!.colors, MedalTones.light.goldGround);
    expect(box.borderRadius, BorderRadius.circular(20));
  });

  test('it takes the colours of the appearance', () {
    for (final (ground, colours) in [
      (MedalGround.peach, MedalTones.dark.peachGround),
      (MedalGround.steel, MedalTones.dark.steelGround),
      (MedalGround.gold, MedalTones.dark.goldGround),
    ]) {
      final box = medalGround(ground, 20, tones: MedalTones.dark);
      expect(box.gradient!.colors, colours);
    }
  });
}
