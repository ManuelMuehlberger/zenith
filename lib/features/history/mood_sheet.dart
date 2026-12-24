import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../ui/controls.dart';
import '../../ui/mood_faces.dart';
import '../../ui/surfaces.dart';
import 'past_workout_controller.dart';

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

  void _choose(int? face) {
    setState(() => _mood = face);
    _save();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 10),
      MoodFaces(selected: _mood, onChanged: _choose),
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
}
