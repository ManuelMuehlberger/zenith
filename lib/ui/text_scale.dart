import 'package:material_ui/material_ui.dart';

/// How large the person set the text, 1 without a change.
///
/// Android enlarges small text by the full setting, larger text by less, and
/// from a size of 100 on not at all. So only a small size tells the setting.
// policy: allow-public-api the one measure for layouts that follow the text.
double textScaleOf(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) / 10;

/// Whether tiles and values stack because the text is large (TY7).
// policy: allow-public-api the one measure for layouts that follow the text.
bool hasLargeText(BuildContext context) =>
    // A little less, as 130% can arrive as 1.2999.
    textScaleOf(context) >= 1.295;
