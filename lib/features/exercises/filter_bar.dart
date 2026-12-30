import 'package:material_ui/material_ui.dart';

import '../../domain/muscle.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/muscle_tiles.dart';
import '../../ui/unfold.dart';
import 'browser_controller.dart';
import 'equipment_sheet.dart';

/// The search field, the one row of chips and the pictures of the parts of the
/// chosen muscle, which stay above the list.
class FilterBar extends StatefulWidget {
  const FilterBar({
    required this.controller,
    required this.search,
    required this.onChanged,
    required this.shape,
    this.roomy = true,
    super.key,
  });
  final BrowserController controller;
  final TextEditingController search;

  /// After the list changed, to show its start.
  final VoidCallback onChanged;

  /// The body on the pictures.
  final FigureShape shape;

  /// False where the keyboard leaves no room for the pictures.
  final bool roomy;

  @override
  State<FilterBar> createState() => _FilterBarState();
}

class _FilterBarState extends State<FilterBar> {
  /// The muscle of the pictures, kept while they fold away.
  Muscle? _pictured;

  BrowserController get _list => widget.controller;
  bool get _open => _list.partsOpen && widget.roomy;

  void _tapChip(MuscleChip chip) {
    if (!widget.roomy) {
      // The keyboard goes away to make room, instead of closing what the
      // user cannot see.
      FocusManager.instance.primaryFocus?.unfocus();
      if (chip == _list.chip && _list.partsOpen) return;
    }
    _list.tapChip(chip);
    widget.onChanged();
  }

  /// `Back`, and `Back, lats` while the pictures do not say which part.
  String _label(Muscle muscle) {
    final part = _list.part;
    if (_open || part == null || part.muscle != muscle) return muscle.label;
    return '${muscle.label}, ${part.short.toLowerCase()}';
  }

  Widget _chips(BuildContext context) {
    final equipment = _list.equipment;
    return ZChips<MuscleChip>(
      padding: const EdgeInsets.symmetric(horizontal: ZSize.margin),
      leading: ZChip(
        equipment == null ? 'Equipment' : equipmentName(equipment),
        icon: ZIcon.down,
        selected: equipment == null ? null : true,
        onPressed: () => showEquipmentSheet(
          context,
          selected: equipment,
          onChosen: (chosen) {
            _list.equipment = chosen;
            widget.onChanged();
          },
        ),
      ),
      choices: [
        const ZChoice(allChip, 'All'),
        for (final muscle in Muscle.values)
          ZChoice((muscle: muscle, cardio: false), _label(muscle)),
        const ZChoice(cardioChip, 'Cardio'),
      ],
      selected: _list.chip,
      expanded: _list.parts.isEmpty ? null : _open,
      onChanged: _tapChip,
    );
  }

  Widget _pictures() {
    if (_list.parts.isNotEmpty) _pictured = _list.chip.muscle;
    final muscle = _pictured;
    // Gone at once, as the keyboard does not wait for a fold.
    if (!widget.roomy) return const SizedBox.shrink();
    return ZUnfold(
      open: _open,
      child: muscle == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: ZSize.gap),
              child: ZMuscleTiles(
                muscle: muscle,
                shape: widget.shape,
                chosen: _list.part,
                onTap: (part) {
                  _list.tapPart(part);
                  widget.onChanged();
                },
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSize.margin),
          child: ZTextField(
            label: 'Search exercises',
            hint: 'Search',
            kind: ZFieldKind.search,
            controller: widget.search,
            leading: const ZGlyph(ZIcon.search, size: 22),
            onChanged: (value) {
              _list.text = value;
              widget.onChanged();
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: ZSize.gap),
          child: _chips(context),
        ),
        _pictures(),
      ],
    );
  }
}
