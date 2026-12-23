import 'package:material_ui/material_ui.dart';

import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import 'history_data.dart';
import 'history_texts.dart';

/// `December` with `9 workouts` at the other end of the card.
class MonthTitle extends StatelessWidget {
  const MonthTitle(this.month, {required this.today, super.key});
  final HistoryMonth month;
  final DateTime today;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 8,
      children: [
        Semantics(
          header: true,
          child: Text(monthTitle(month.month, today), style: ZText.heading),
        ),
        Text(
          countText(month.workouts.length, 'workout'),
          style: ZText.small.copyWith(color: context.z.inkSoft),
        ),
      ],
    ),
  );
}
