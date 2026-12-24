import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import 'history_texts.dart';
import 'past_workout_controller.dart';

const _faceSize = 56.0;

/// Mood and note of a past workout. Changes apply at once.
void showMoodSheet(BuildContext context, PastWorkoutController controller) =>
    unawaited(
      showZSheet<void>(
        context,
        title: 'How was it?',
        builder: (_) => _Content(controller),
        bottom: (sheet) =>
            ZButton('Done', onPressed: () => Navigator.of(sheet).pop()),
      ),
    );

class _Content extends StatefulWidget {
  const _Content(this.controller);
  final PastWorkoutController controller;

  @override
  State<_Content> createState() => _ContentState();
}

class _ContentState extends State<_Content> {
  late final _note = TextEditingController(
    text: widget.controller.workout?.note,
  );
  late var _mood = widget.controller.workout?.mood;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _save() =>
      widget.controller.setFeeling(mood: _mood, note: _note.text.trim());

  void _choose(int face) {
    // Tapping the chosen face again takes it back.
    setState(() => _mood = face == _mood ? null : face);
    _save();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 10),
      LayoutBuilder(
        builder: (context, constraints) {
          // Five stay side by side on the narrowest screens.
          final size = (constraints.maxWidth / 5 - 4).clamp(
            ZSize.touch,
            _faceSize,
          );
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var face = 1; face <= 5; face++) _face(context, face, size),
            ],
          );
        },
      ),
      const SizedBox(height: 16),
      ZTextField(
        label: 'Note',
        controller: _note,
        maxLines: 3,
        onChanged: (_) => _save(),
      ),
      const SizedBox(height: 14),
    ],
  );

  Widget _face(BuildContext context, int face, double size) {
    final selected = face == _mood;
    final z = context.z;
    return ZTap(
      label: moodWords[face - 1],
      selected: selected,
      corner: size / 2,
      onTap: () => _choose(face),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? z.selected : z.page,
        ),
        child: DefaultTextStyle.merge(
          style: ZText.body.copyWith(color: selected ? z.onSelected : z.ink),
          child: MoodFace(face),
        ),
      ),
    );
  }
}
