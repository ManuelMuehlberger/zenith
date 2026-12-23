import 'package:material_ui/material_ui.dart';

import 'exercise_browser.dart';

/// Chooses exercises and pops with their ids. With [single], as for a swap, one
/// tap chooses.
class ExercisePickerPage extends StatelessWidget {
  const ExercisePickerPage({this.single = false, super.key});
  final bool single;

  @override
  Widget build(BuildContext context) =>
      ExerciseBrowser(mode: single ? BrowserMode.swap : BrowserMode.add);
}
