import 'package:material_ui/material_ui.dart';

import '../../domain/history.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import 'calendar_days.dart';
import 'home_words.dart';

/// The workouts card opened: one of three months with its covers.
class OpenCalendar extends StatelessWidget {
  const OpenCalendar({
    required this.today,
    required this.history,
    required this.month,
    required this.onMonth,
    required this.onClose,
    required this.onWorkout,
    required this.onHistory,
    super.key,
  });
  final DateTime today;
  final List<PastWorkout> history;

  /// The first day of the month shown.
  final DateTime month;
  final ValueChanged<DateTime> onMonth;
  final VoidCallback onClose;
  final ValueChanged<String> onWorkout;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(context),
        const SizedBox(height: 2),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: _months(context),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: MonthDays(
            month: month,
            today: today,
            history: history,
            onWorkout: onWorkout,
            onHistory: onHistory,
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: _all(context),
        ),
      ],
    ),
  );

  Widget _title(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 18, right: 6),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: const Text('Workouts', style: ZText.label),
          ),
        ),
        ZTap(
          label: 'Close',
          onTap: onClose,
          corner: ZSize.touch / 2,
          onDark: true,
          child: SizedBox.square(
            dimension: ZSize.touch,
            child: Center(
              child: ZGlyph(ZIcon.close, size: 20, color: context.z.onNight),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _months(BuildContext context) {
    final z = context.z;
    return DecoratedBox(
      decoration: ShapeDecoration(
        // Darker than the card: ink under the shade of a backdrop.
        color: Color.alphaBlend(z.backdrop.withValues(alpha: 0.4), z.training),
        shape: const StadiumBorder(),
      ),
      child: Row(
        children: [
          for (var back = 2; back >= 0; back--)
            Expanded(
              child: _Month(
                month: DateTime(today.year, today.month - back),
                count: workoutsInMonth(
                  history,
                  DateTime(today.year, today.month - back),
                ),
                selected: month == DateTime(today.year, today.month - back),
                onTap: onMonth,
              ),
            ),
        ],
      ),
    );
  }

  Widget _all(BuildContext context) {
    final z = context.z;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: z.nightRaised)),
      ),
      child: ZTap(
        label: 'All workouts, ${history.length}',
        onTap: onHistory,
        corner: ZSize.iconCorner,
        onDark: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(
            spacing: 8,
            children: [
              const Expanded(child: Text('All workouts', style: ZText.name)),
              Text(
                numberText(history.length),
                style: ZText.small.copyWith(color: z.onNightSoft),
              ),
              ZGlyph(ZIcon.next, size: 18, color: z.onNight),
            ],
          ),
        ),
      ),
    );
  }
}

class _Month extends StatelessWidget {
  const _Month({
    required this.month,
    required this.count,
    required this.selected,
    required this.onTap,
  });
  final DateTime month;
  final int count;
  final bool selected;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final (ink, soft) = selected
        ? (z.ink, z.inkSoft)
        : (z.onNight, z.onNightSoft);
    return ZTap(
      label: '${monthName(month)}, ${countText(count, 'workout')}',
      selected: selected,
      onTap: () => onTap(month),
      corner: ZSize.touch / 2,
      onDark: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: ZSize.touch),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: selected
            ? ShapeDecoration(color: z.card, shape: const StadiumBorder())
            : null,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            spacing: 8,
            children: [
              Text(
                monthName(month).substring(0, 3),
                style: ZText.smallStrong.copyWith(color: ink),
              ),
              Text(
                numberText(count),
                style: ZText.smallStrong.copyWith(color: soft),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
