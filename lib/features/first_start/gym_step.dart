import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import '../../ui/training.dart';

/// The space beside the text of a card.
const _side = EdgeInsets.symmetric(horizontal: ZSize.cardPadding);

/// What the gym has: plates, dumbbells, rest and cardio machines. Everything is
/// filled in already.
// policy: allow-public-api a step of the first start.
class GymStep extends StatelessWidget {
  const GymStep({required this.profile, required this.onChanged, super.key});

  /// The answers so far, in the chosen unit.
  final Profile profile;
  final ValueChanged<Profile> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: ZSize.gap,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: Text(
          'You can change this later in Profile.',
          style: ZText.body.copyWith(color: context.z.inkSoft),
        ),
      ),
      const ZSectionTitle('Weights'),
      _weights(),
      const ZSectionTitle('Cardio'),
      ZCard(
        padding: _side,
        child: ZSettingLine(
          title: 'Highest level',
          line: false,
          child: HighestLevelStepper(
            level: profile.highestLevel,
            onChanged: (level) =>
                onChanged(profile.copyWith(highestLevel: level)),
          ),
        ),
      ),
    ],
  );

  Widget _weights() => ZCard(
    padding: const EdgeInsets.only(top: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: _side,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              const ZSectionTitle('Plate colours'),
              PlateColourChoice(
                selected: profile.plateColours,
                onChanged: (colours) =>
                    onChanged(profile.copyWith(plateColours: colours)),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
        _Plates(profile: profile, onChanged: onChanged),
        Padding(
          padding: _side,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ZSettingLine(
                title: 'Heaviest dumbbell',
                beside: gymStepperWidth,
                child: HeaviestDumbbellStepper(
                  dumbbells: profile.dumbbells,
                  unit: profile.unit,
                  onChanged: (next) => onChanged(profile.withDumbbells(next)),
                ),
              ),
              ZSettingLine(
                title: 'Rest between sets',
                beside: gymStepperWidth,
                child: RestStepper(
                  seconds: profile.restSeconds,
                  onChanged: (seconds) =>
                      onChanged(profile.copyWith(restSeconds: seconds)),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Every plate size of the unit side by side. A tap switches one off and on.
class _Plates extends StatelessWidget {
  const _Plates({required this.profile, required this.onChanged});
  final Profile profile;
  final ValueChanged<Profile> onChanged;

  /// The smallest target of a plate, and the largest face.
  static const _target = 48.0;
  static const _face = 45.0;
  static const _mostInset = 12.0;

  List<double> get _off =>
      profile.unit == WeightUnit.kg ? profile.platesOffKg : profile.platesOffLb;

  void _toggle(double size) {
    final off = _off.contains(size)
        ? [
            for (final other in _off)
              if (other != size) other,
          ]
        : [..._off, size];
    onChanged(
      profile.unit == WeightUnit.kg
          ? profile.copyWith(platesOffKg: off)
          : profile.copyWith(platesOffLb: off),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: _side,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: context.z.line)),
          ),
          child: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: ZSectionTitle(
              'Plates',
              note: '${profile.unit.name}, tap what you have',
            ),
          ),
        ),
      ),
      LayoutBuilder(builder: (context, box) => _row(box.maxWidth)),
      const SizedBox(height: 8),
    ],
  );

  /// In one line where each plate can still be tapped, else in two even ones.
  Widget _row(double width) {
    final sizes = plateSizes(profile.unit);
    final inset = ((width - sizes.length * _target) / 2).clamp(0.0, _mostInset);
    final room = width - 2 * inset;
    final fit = math.max(1, room ~/ _target);
    final inLine = (sizes.length / (sizes.length / fit).ceil()).ceil();
    final cell = room / inLine;
    final onlyOne = sizes.where((size) => !_off.contains(size)).length == 1;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      child: Wrap(
        children: [
          for (final size in sizes)
            _plate(size, cell, last: onlyOne && !_off.contains(size)),
        ],
      ),
    );
  }

  /// The [last] plate that is on cannot be switched off.
  Widget _plate(double size, double cell, {required bool last}) {
    final on = !_off.contains(size);
    // A hair less, so that rounding never breaks a full line.
    final width = cell - 0.01;
    return Semantics(
      container: true,
      child: ZTap(
        label: '${numberText(size)} ${profile.unit.name}',
        toggled: on,
        corner: _target / 2,
        onTap: last ? null : () => _toggle(size),
        child: SizedBox(
          width: width,
          height: _target + 4,
          child: Center(
            child: PlateFace(
              weight: size,
              unit: profile.unit,
              colours: profile.plateColours,
              size: math.min(_face, width - 3),
              off: !on,
            ),
          ),
        ),
      ),
    );
  }
}
