// policy: no-test-needed only starts DebugApp, which has its own test.
import 'package:material_ui/material_ui.dart';

import 'dev/debug_app.dart';

/// The new app with sample data: `flutter run -t lib/main_sample.dart`.
void main() => runApp(const DebugApp());
