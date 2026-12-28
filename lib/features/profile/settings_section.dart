import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';

/// A titled group of rows on the page.
class SettingsSection extends StatelessWidget {
  const SettingsSection(this.title, {required this.rows, super.key});
  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ZSectionTitle(title),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(children: rows),
      ),
    ],
  );
}

/// A setting that is on or off. The whole row toggles it.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    super.key,
  });
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  // One node of its own for screen readers and one stop for the keyboard.
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: ZTap(
      label: subtitle == null ? title : '$title. $subtitle',
      toggled: value,
      corner: ZSize.iconCorner,
      onTap: () => onChanged(!value),
      child: ZRow(
        title: title,
        subtitle: subtitle,
        kind: ZRowKind.setting,
        trailing: ExcludeFocus(
          child: ZSwitch(label: title, value: value, onChanged: onChanged),
        ),
      ),
    ),
  );
}
