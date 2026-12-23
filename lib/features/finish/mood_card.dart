import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import 'finish_draft.dart';

const _words = ['Bad', 'Not great', 'Okay', 'Good', 'Great'];
const _faceSize = 56.0;

/// The mood and a note, both optional.
class MoodCard extends StatelessWidget {
  const MoodCard({required this.draft, super.key});
  final FinishDraft draft;

  @override
  Widget build(BuildContext context) => ZCard(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueListenableBuilder(
          valueListenable: draft.mood,
          builder: (context, mood, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [_title(mood), _faces(mood)],
          ),
        ),
        const SizedBox(height: 10),
        _Note(draft: draft),
      ],
    ),
  );

  Widget _title(int? mood) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 2),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 8,
      children: [
        Semantics(
          header: true,
          child: const Text('How was it?', style: ZText.label),
        ),
        if (mood != null)
          Semantics(
            liveRegion: true,
            child: Text(_words[mood - 1], style: ZText.small),
          ),
      ],
    ),
  );

  Widget _faces(int? mood) => LayoutBuilder(
    builder: (context, constraints) {
      // Five stay side by side on the narrowest screens.
      final size = (constraints.maxWidth / 5 - 4).clamp(ZSize.touch, _faceSize);
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var face = 1; face <= 5; face++)
            _Face(
              face: face,
              size: size,
              selected: face == mood,
              // Tapping the chosen face again takes it back.
              onTap: () => draft.mood.value = face == mood ? null : face,
            ),
        ],
      );
    },
  );
}

class _Face extends StatelessWidget {
  const _Face({
    required this.face,
    required this.size,
    required this.selected,
    required this.onTap,
  });
  final int face;
  final double size;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ZTap(
    label: _words[face - 1],
    selected: selected,
    corner: size / 2,
    onTap: onTap,
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? context.z.selected : context.z.page,
      ),
      child: DefaultTextStyle.merge(
        style: ZText.body.copyWith(
          color: selected ? context.z.onSelected : context.z.ink,
        ),
        child: MoodFace(face),
      ),
    ),
  );
}

class _Note extends StatefulWidget {
  const _Note({required this.draft});
  final FinishDraft draft;

  @override
  State<_Note> createState() => _NoteState();
}

class _NoteState extends State<_Note> {
  final _area = FocusNode(canRequestFocus: false, skipTraversal: true);

  @override
  void dispose() {
    _area.dispose();
    super.dispose();
  }

  /// Opens the field with the keyboard, so that one tap is enough.
  void _open() {
    setState(() => widget.draft.noting = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _area.descendants.firstOrNull?.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) => widget.draft.noting
      ? Focus(
          focusNode: _area,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ZTextField(
              label: 'Note',
              controller: widget.draft.note,
              maxLines: 3,
            ),
          ),
        )
      : ZTap(
          label: 'Add a note',
          corner: ZSize.iconCorner,
          onTap: _open,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: context.z.line)),
            ),
            child: const Row(
              spacing: 8,
              children: [
                Expanded(child: Text('Add a note', style: ZText.name)),
                ZGlyph(ZIcon.add, size: 20),
              ],
            ),
          ),
        );
}
