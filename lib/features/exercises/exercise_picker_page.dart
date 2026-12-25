import 'package:material_ui/material_ui.dart';

import 'exercise_browser.dart';

/// Chooses exercises and pops with their ids. With [single], as for a swap, one
/// tap chooses. See [ExerciseBrowser] for [replacing] and [unavailable].
class ExercisePickerPage extends StatelessWidget {
  const ExercisePickerPage({
    this.single = false,
    this.replacing,
    this.unavailable = const {},
    super.key,
  });
  final bool single;
  final String? replacing;
  final Set<String> unavailable;

  @override
  Widget build(BuildContext context) => ExerciseBrowser(
    mode: single ? BrowserMode.swap : BrowserMode.add,
    replacing: replacing,
    unavailable: unavailable,
  );
}
