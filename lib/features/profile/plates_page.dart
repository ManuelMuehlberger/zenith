import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import '../../ui/training.dart';
import 'profile_controller.dart';
import 'profile_note.dart';

/// The colours of the plates, which plates and dumbbells the gym has, and how
/// high its cardio machines go.
class PlatesPage extends StatefulWidget {
  const PlatesPage({super.key});

  @override
  State<PlatesPage> createState() => _PlatesPageState();
}

class _PlatesPageState extends State<PlatesPage> {
  AppStores? _stores;
  ProfileController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stores = AppScope.of(context);
    if (stores == _stores) return;
    _stores = stores;
    _controller?.dispose();
    final navigator = Navigator.of(context);
    _controller = ProfileController(
      stores.profile,
      onWriteFailed: () => noteOn(navigator, "Couldn't save the change"),
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  static List<double> _off(Profile profile) =>
      profile.unit == WeightUnit.kg ? profile.platesOffKg : profile.platesOffLb;

  /// Switches [size] to [on]. The last one that is on stays.
  void _set(double size, {required bool on}) => _controller!.apply((profile) {
    final off = [
      for (final other in _off(profile))
        if (other != size) other,
      if (!on) size,
    ];
    if (plateSizes(profile.unit).every(off.contains)) return profile;
    return profile.unit == WeightUnit.kg
        ? profile.copyWith(platesOffKg: off)
        : profile.copyWith(platesOffLb: off);
  });

  Widget _title(String text) =>
      Semantics(header: true, child: Text(text, style: ZText.label));

  Widget _colours(Profile profile) => ZCard(
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        _title('Colours'),
        Row(
          spacing: 8,
          children: [
            for (final colours in PlateColours.values)
              Expanded(child: _choice(colours, profile.plateColours)),
          ],
        ),
      ],
    ),
  );

  Widget _choice(PlateColours colours, PlateColours chosen) {
    final z = context.z;
    final on = colours == chosen;
    final label = switch (colours) {
      PlateColours.zenith => 'Zenith',
      PlateColours.competition => 'Competition',
      PlateColours.iron => 'Iron',
    };
    return ZTap(
      label: label,
      selected: on,
      corner: 22,
      onTap: () => _controller!.apply((p) => p.copyWith(plateColours: colours)),
      child: Container(
        height: ZSize.touch,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: on ? z.selected : z.fill,
          shape: const StadiumBorder(),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: ZText.smallStrong.copyWith(color: on ? z.onSelected : z.ink),
          ),
        ),
      ),
    );
  }

  Widget _gym(Profile profile) {
    final off = _off(profile);
    final sizes = plateSizes(profile.unit);
    final onlyOne = sizes.where((size) => !off.contains(size)).length == 1;
    return ZCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title('Plates'),
          const SizedBox(height: 12),
          for (final size in sizes)
            _PlateRow(
              size: size,
              unit: profile.unit,
              colours: profile.plateColours,
              on: !off.contains(size),
              // The last one cannot be switched off.
              onChanged: onlyOne && !off.contains(size)
                  ? null
                  : (on) => _set(size, on: on),
            ),
        ],
      ),
    );
  }

  Widget _dumbbells(Profile profile) => ZCard(
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title('Dumbbells'),
        const SizedBox(height: 12),
        DumbbellSizes(
          key: ValueKey(profile.unit),
          dumbbells: profile.dumbbells,
          unit: profile.unit,
          onChanged: (next) =>
              _controller!.apply((profile) => profile.withDumbbells(next)),
        ),
      ],
    ),
  );

  Widget _cardio(Profile profile) {
    final highest = profile.highestLevel;
    void change(int by) => _controller!.apply(
      (profile) => profile.copyWith(
        highestLevel: (profile.highestLevel + by).clamp(
          leastHighestLevel,
          mostHighestLevel,
        ),
      ),
    );
    return ZCard(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: ZSettingLine(
        title: 'Highest level',
        line: false,
        child: ZStepper(
          value: '$highest',
          valueWidth: 96,
          lessLabel: 'Lower the highest level',
          moreLabel: 'Raise the highest level',
          onLess: highest <= leastHighestLevel ? null : () => change(-1),
          onMore: highest >= mostHighestLevel ? null : () => change(1),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller!,
    builder: (context, _) {
      final profile = _controller!.profile;
      return ZPage(
        header: const ZHeader(title: 'Gym equipment'),
        children: [
          const ZSectionTitle('Weights'),
          _colours(profile),
          _gym(profile),
          _dumbbells(profile),
          const ZSectionTitle('Cardio'),
          _cardio(profile),
        ],
      );
    },
  );
}

/// One plate size with its switch. The whole row toggles it.
class _PlateRow extends StatelessWidget {
  const _PlateRow({
    required this.size,
    required this.unit,
    required this.colours,
    required this.on,
    required this.onChanged,
  });
  final double size;
  final WeightUnit unit;
  final PlateColours colours;
  final bool on;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final title = '${numberText(size)} ${unit.name}';
    final change = onChanged;
    return Semantics(
      container: true,
      child: ZTap(
        label: title,
        toggled: on,
        corner: ZSize.iconCorner,
        onTap: change == null ? null : () => change(!on),
        child: Container(
          constraints: const BoxConstraints(minHeight: 61),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: context.z.line)),
          ),
          child: Row(
            spacing: 14,
            children: [
              PlateFace(
                weight: size,
                unit: unit,
                colours: colours,
                size: 42,
                off: !on,
              ),
              Expanded(child: Text(title, style: ZText.name)),
              ExcludeFocus(
                child: IgnorePointer(
                  ignoring: change == null,
                  child: ZSwitch(
                    label: title,
                    value: on,
                    onChanged: (next) => change?.call(next),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
