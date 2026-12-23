import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../controls.dart';
import '../icons.dart';

/// Every state of the components in controls.dart.
class ControlsGallery extends StatefulWidget {
  const ControlsGallery({super.key});

  @override
  State<ControlsGallery> createState() => _ControlsGalleryState();
}

class _ControlsGalleryState extends State<ControlsGallery> {
  final _text = TextEditingController();
  var _choice = 0;
  var _on = true;
  var _sets = 3;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  static const _choices = [ZChoice(0, 'Same sets'), ZChoice(1, 'Each set')];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      for (final kind in ZButtonKind.values)
        ZButton(kind.name, kind: kind, onPressed: () {}),
      const ZButton('Give it a name', onPressed: null),
      ZButton(
        'Delete',
        kind: ZButtonKind.quiet,
        danger: true,
        icon: ZIcon.delete,
        onPressed: () {},
      ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ZSmallButton('Finish', onPressed: () {}),
          ZSmallButton('Add', dashed: true, onPressed: () {}),
          ZIconButton(ZIcon.add, label: 'Add', filled: true, onPressed: () {}),
          ZIconButton(ZIcon.close, label: 'Close', onPressed: () {}),
          ZRadio(selected: _on),
          const ZRadio(selected: false),
          ZSwitch(
            label: 'Vibrate',
            value: _on,
            onChanged: (value) => setState(() => _on = value),
          ),
        ],
      ),
      ZSegments<int>(
        choices: _choices,
        selected: _choice,
        onChanged: (value) => setState(() => _choice = value),
      ),
      ZChips<int>(
        choices: _choices,
        selected: _choice,
        onChanged: (value) => setState(() => _choice = value),
      ),
      ZStepper(
        value: '$_sets',
        lessLabel: 'Less sets',
        moreLabel: 'More sets',
        onLess: _sets <= 1 ? null : () => setState(() => _sets--),
        onMore: _sets >= 10 ? null : () => setState(() => _sets++),
      ),
      ZTextField(label: 'Workout name', controller: _text),
      Container(
        color: context.z.training,
        padding: const EdgeInsets.all(12),
        child: Column(
          spacing: 10,
          children: [
            ZSmallButton('Skip', onDark: true, onPressed: () {}),
            ZIconButton(
              ZIcon.moreHorizontal,
              label: 'Exercise options',
              onDark: true,
              onPressed: () {},
            ),
            ZSegments<int>(
              choices: _choices,
              selected: _choice,
              onDark: true,
              onChanged: (value) => setState(() => _choice = value),
            ),
          ],
        ),
      ),
    ],
  );
}
