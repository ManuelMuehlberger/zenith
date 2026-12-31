import 'package:material_ui/material_ui.dart';

import '../../domain/set_kind.dart';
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
  final _name = TextEditingController();
  final _search = TextEditingController();
  final _notes = TextEditingController();
  final _password = TextEditingController();
  final _title = TextEditingController();
  var _choice = 0;
  var _muscle = 0;
  var _on = true;
  var _sets = 3;
  var _kind = SetKind.normal;

  @override
  void dispose() {
    _name.dispose();
    _search.dispose();
    _notes.dispose();
    _password.dispose();
    _title.dispose();
    super.dispose();
  }

  static const _choices = [ZChoice(0, 'Same sets'), ZChoice(1, 'Each set')];
  static const _muscles = [
    ZChoice(0, 'All'),
    ZChoice(1, 'Chest'),
    ZChoice(2, 'Back'),
    ZChoice(3, 'Shoulders'),
    ZChoice(4, 'Biceps'),
    ZChoice(5, 'Quads'),
    ZChoice(6, 'Hamstrings'),
  ];

  void _choose(int value) => setState(() => _choice = value);

  Widget _card(Color color, List<Widget> children) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(ZSize.cardCorner),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: children,
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      _card(context.z.card, _buttons()),
      _card(context.z.accent, [
        ZButton(
          'Start workout',
          onColor: true,
          onOrange: true,
          onPressed: () {},
        ),
        ZButton(
          'Edit',
          kind: ZButtonKind.second,
          onColor: true,
          onOrange: true,
          onPressed: () {},
        ),
        ZSegments<int>(
          choices: _choices,
          selected: _choice,
          onColor: true,
          hug: true,
          onChanged: _choose,
        ),
      ]),
      _card(context.z.card, [..._choiceControls(), _kinds()]),
      _chips(),
      ZSegments<int>(
        choices: _choices,
        selected: _choice,
        onPage: true,
        hug: true,
        onChanged: _choose,
      ),
      _card(context.z.card, _inputs()),
      _card(context.z.training, [..._onDark(), _kinds(onDark: true)]),
    ],
  );

  List<Widget> _buttons() => [
    for (final kind in ZButtonKind.values)
      ZButton(kind.name, kind: kind, onPressed: () {}),
    const ZButton('Give it a name', onPressed: null),
    ZButton(
      'Swap',
      kind: ZButtonKind.second,
      icon: ZIcon.swap,
      onPressed: () {},
    ),
    ZButton(
      'Remove folder',
      kind: ZButtonKind.quiet,
      danger: true,
      icon: ZIcon.delete,
      onPressed: () {},
    ),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final kind in ZSmallKind.values)
          ZSmallButton(kind.name, kind: kind, onPressed: () {}),
        ZSmallButton('Add', dashed: true, onPressed: () {}),
        const ZSmallButton('Not yet', onPressed: null),
        ZIconButton(ZIcon.add, label: 'Add', filled: true, onPressed: () {}),
        ZIconButton(ZIcon.close, label: 'Close', onPressed: () {}),
        ZInfoButton(label: 'What this means', onPressed: () {}),
      ],
    ),
  ];

  List<Widget> _choiceControls() => [
    Wrap(
      spacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ZRadio(selected: _on),
        ZRadio(selected: !_on),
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
      hug: true,
      onChanged: _choose,
    ),
    ZSegments<int>(choices: _choices, selected: _choice, onChanged: _choose),
    for (final size in const <double>[44, 56])
      Center(child: _stepper(size: size)),
    Center(child: _stepper(compact: true)),
  ];

  Widget _stepper({double size = 44, bool compact = false}) => ZStepper(
    value: '$_sets',
    size: size,
    compact: compact,
    lessLabel: 'Fewer sets',
    moreLabel: 'More sets',
    onLess: _sets <= 1 ? null : () => setState(() => _sets--),
    onMore: _sets >= 10 ? null : () => setState(() => _sets++),
  );

  Widget _kinds({bool onDark = false}) => ZSetKinds(
    kind: _kind,
    name: 'Set 3',
    onDark: onDark,
    onChanged: (kind) => setState(() => _kind = kind),
    onRemove: () {},
  );

  Widget _chips() => ZChips<int>(
    leading: ZChip('Equipment', icon: ZIcon.down, onPressed: () {}),
    choices: _muscles,
    selected: _muscle,
    onChanged: (value) => setState(() => _muscle = value),
  );

  List<Widget> _inputs() => [
    ZTextField(
      label: 'Search exercises',
      hint: 'Search',
      kind: ZFieldKind.search,
      leading: const ZGlyph(ZIcon.search, size: 22),
      controller: _search,
    ),
    ZTextField(label: 'Your name', kind: ZFieldKind.title, controller: _title),
    ZTextField(label: 'Name', kind: ZFieldKind.name, controller: _name),
    ZTextField(
      label: 'Password',
      input: ZFieldInput.secret,
      controller: _password,
    ),
    ZTextField(
      label: 'Notes',
      hint: 'Setup, grip, seat height',
      maxLines: 3,
      controller: _notes,
    ),
  ];

  List<Widget> _onDark() => [
    Wrap(
      spacing: 8,
      children: [
        ZSmallButton(
          '+30 s',
          kind: ZSmallKind.quiet,
          onDark: true,
          onPressed: () {},
        ),
        ZSmallButton('Skip', onDark: true, onPressed: () {}),
        ZMoreButton(label: 'Exercise options', onDark: true, onPressed: () {}),
        ZInfoButton(label: 'What this means', onDark: true, onPressed: () {}),
      ],
    ),
    ZSegments<int>(
      choices: _choices,
      selected: _choice,
      onDark: true,
      onChanged: _choose,
    ),
    ZChips<int>(
      choices: _muscles,
      selected: _muscle,
      onDark: true,
      onChanged: (value) => setState(() => _muscle = value),
    ),
  ];
}
