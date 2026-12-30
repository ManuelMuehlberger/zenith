import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';

/// The name of a picker and, at the other end, what it is at. A screen reader
/// hears both from the picker itself.
// policy: allow-public-api the time and the level of cardio
class PickerTitle extends StatelessWidget {
  const PickerTitle(this.name, this.value, {super.key});
  final String name;
  final String value;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 12,
          children: [
            Text(name, style: ZText.label),
            Text(
              value,
              // The large number grows less (TY6).
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.3),
              style: ZText.heading.copyWith(
                fontSize: 26,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
