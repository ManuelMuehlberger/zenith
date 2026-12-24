import 'package:material_ui/material_ui.dart';

import 'exercise_browser.dart';

/// All exercises, to read about them.
class ExerciseLibraryPage extends StatelessWidget {
  const ExerciseLibraryPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const ExerciseBrowser(mode: BrowserMode.library);
}
