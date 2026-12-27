import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/plan.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';

/// How the weight of an exercise goes on: "Weight", the three pictures and what
/// that means for next time.
// policy: allow-public-api part of the exercise sheet
class WeightPart extends StatelessWidget {
  const WeightPart({
    required this.way,
    this.onWay,
    this.onInfo,
    this.caption,
    this.next,
    this.stepper,
    super.key,
  });
  final WeightWay way;

  /// Null leaves the pictures out.
  final ValueChanged<WeightWay>? onWay;

  /// Explains the three ways, from a button beside "Weight".
  final VoidCallback? onInfo;

  /// What the way means, `What you lifted last`.
  final String? caption;

  /// The weight of next time, `80 kg`.
  final String? next;

  /// Sets the weight, in place of [next].
  final Widget? stepper;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: context.z.line)),
    ),
    padding: EdgeInsets.only(top: _explains ? 2 : 14, bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(context),
        // The button of the title brings its own room below it.
        if (!_explains) const SizedBox(height: 12),
        if (onWay case final onWay?) WayPictures(way, onChanged: onWay),
        if (_under(context) case final under?) ...[
          if (onWay != null) const SizedBox(height: 12),
          under,
        ],
      ],
    ),
  );

  /// Without the pictures there is nothing to explain.
  bool get _explains => onWay != null && onInfo != null;

  Widget _title(BuildContext context) {
    const name = Text('Weight', style: ZText.name);
    if (!_explains) return name;
    return Row(
      spacing: 2,
      children: [
        const Flexible(child: name),
        ZTap(
          label: 'What the three mean',
          corner: ZSize.touch / 2,
          onTap: onInfo,
          child: SizedBox.square(
            dimension: ZSize.touch,
            child: Center(
              child: ZGlyph(ZIcon.info, size: 20, color: context.z.inkSoft),
            ),
          ),
        ),
      ],
    );
  }

  Widget? _under(BuildContext context) {
    final soft = ZText.small.copyWith(color: context.z.inkSoft);
    final words = caption == null ? null : Text(caption!, style: soft);
    final large = hasLargeText(context);
    if (stepper case final stepper?) {
      if (words == null) {
        return Align(alignment: Alignment.centerRight, child: stepper);
      }
      return large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                words,
                Align(alignment: Alignment.centerRight, child: stepper),
              ],
            )
          : Row(
              spacing: 8,
              children: [
                Expanded(child: words),
                stepper,
              ],
            );
    }
    final next = this.next;
    if (next == null) return words;
    final value = MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Next time', style: soft),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Text(next, style: ZText.title),
          ),
        ],
      ),
    );
    if (words == null) return value;
    return large
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [value, words],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              value,
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: words,
                ),
              ),
            ],
          );
  }
}

/// The heights of the bars of each way: two workouts before, in grey, and four
/// to come.
const _bars = {
  WeightWay.last: [18.0, 32.0, 32.0, 32.0, 32.0, 32.0],
  WeightWay.climbs: [18.0, 32.0, 32.0, 45.0, 45.0, 59.0],
  WeightWay.fixed: [32.0, 32.0, 32.0, 32.0, 32.0, 32.0],
};
const _before = 2;
const _tallest = 59.0;
const _barWidth = 11.0;
const _barGap = 2.5;

/// The three ways as small pictures of bars, the chosen one filled. From 130%
/// text on they stand below each other.
// policy: allow-public-api part of the exercise sheet
class WayPictures extends StatelessWidget {
  const WayPictures(this.way, {required this.onChanged, super.key});
  final WeightWay way;
  final ValueChanged<WeightWay> onChanged;

  @override
  Widget build(BuildContext context) {
    final large = hasLargeText(context);
    final tiles = [
      for (final choice in WeightWay.values) _tile(context, choice, large),
    ];
    if (large) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: tiles,
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [for (final tile in tiles) Expanded(child: tile)],
      ),
    );
  }

  Widget _tile(BuildContext context, WeightWay choice, bool large) {
    final z = context.z;
    final on = choice == way;
    final label = Text(
      choice.label,
      style: ZText.smallStrong.copyWith(color: on ? z.onSelected : z.ink),
    );
    final bars = _Bars(_bars[choice]!);
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        child: ZTap(
          label: choice.label,
          selected: on,
          corner: ZSize.iconCorner + 4,
          onDark: on,
          onTap: () => onChanged(choice),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: on ? z.selected : z.fill,
              borderRadius: const BorderRadius.all(
                Radius.circular(ZSize.iconCorner + 4),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(11, 14, 11, 12),
              child: large
                  ? Row(
                      spacing: 14,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        SizedBox(width: 80, child: bars),
                        Expanded(child: label),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      spacing: 9,
                      children: [
                        bars,
                        FittedBox(fit: BoxFit.scaleDown, child: label),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Drawn as wide as there is room, up to their usual width.
class _Bars extends StatelessWidget {
  const _Bars(this.heights);
  final List<double> heights;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: const Size(double.infinity, _tallest),
      painter: _BarsPainter(heights, context.z.dashed, context.z.accent),
    ),
  );
}

class _BarsPainter extends CustomPainter {
  const _BarsPainter(this.heights, this.before, this.coming);
  final List<double> heights;
  final Color before;
  final Color coming;

  @override
  void paint(Canvas canvas, Size size) {
    final count = heights.length;
    final width = min(_barWidth, (size.width - (count - 1) * _barGap) / count);
    for (final (i, height) in heights.indexed) {
      final bar = Rect.fromLTWH(
        i * (width + _barGap),
        size.height - height,
        width,
        height,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bar, const Radius.circular(4)),
        Paint()..color = i < _before ? before : coming,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.heights != heights || old.before != before || old.coming != coming;
}

/// What each of the three ways means, with its picture. The example of the
/// climbing one goes [from] so many reps [to] so many and a [step] such as
/// `2.5 kg`.
// policy: allow-public-api opened from the exercise sheet
Future<void> showWaysSheet(
  BuildContext context, {
  required int from,
  required int to,
  required String step,
}) {
  final meanings = {
    WeightWay.last:
        'You start with the weight you lifted last. Change it whenever you '
        'like.',
    WeightWay.climbs:
        'Reps are a range, such as $from to $to. Once every set reached $to, '
        'next time starts $step heavier with $from reps.',
    WeightWay.fixed:
        'Always the weight you set here, whatever you lifted last.',
  };
  return showZSheet<void>(
    context,
    title: 'Weight',
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final way in WeightWay.values) _Meaning(way, meanings[way]!),
        const SizedBox(height: 10),
      ],
    ),
    bottom: (sheet) =>
        ZButton('Done', onPressed: () => Navigator.of(sheet).pop()),
  );
}

/// One way: its name, its picture and what it means. From 130% text on the
/// words stand below the picture.
class _Meaning extends StatelessWidget {
  const _Meaning(this.way, this.words);
  final WeightWay way;
  final String words;

  @override
  Widget build(BuildContext context) {
    final picture = SizedBox(width: 80, child: _Bars(_bars[way]!));
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(way.label, style: ZText.name),
        Text(words, style: ZText.body.copyWith(color: context.z.inkSoft)),
      ],
    );
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: hasLargeText(context)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [picture, text],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 16,
                children: [
                  picture,
                  Expanded(child: text),
                ],
              ),
      ),
    );
  }
}

/// The range of an exercise that climbs, on two steppers that never cross.
/// Done when the sheet is closed.
// policy: allow-public-api opened from the exercise sheet
Future<void> showRangeSheet(
  BuildContext context, {
  required int from,
  required int to,
  required int most,
  required void Function(int from, int to) onChanged,
}) {
  final range = ValueNotifier((from: from, to: to));
  void set(int from, int to) {
    range.value = (from: from, to: to);
    onChanged(from, to);
  }

  return showZSheet<void>(
    context,
    title: 'Reps',
    builder: (_) => ValueListenableBuilder(
      valueListenable: range,
      builder: (context, value, _) {
        final (:from, :to) = value;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _RangeLine(
              'From',
              from,
              onLess: from <= 1 ? null : () => set(from - 1, to),
              onMore: from >= to ? null : () => set(from + 1, to),
            ),
            _RangeLine(
              'To',
              to,
              onLess: to <= from ? null : () => set(from, to - 1),
              onMore: to >= most ? null : () => set(from, to + 1),
            ),
            const SizedBox(height: 10),
          ],
        );
      },
    ),
    bottom: (sheet) =>
        ZButton('Done', onPressed: () => Navigator.of(sheet).pop()),
  );
}

class _RangeLine extends StatelessWidget {
  const _RangeLine(
    this.name,
    this.value, {
    required this.onLess,
    required this.onMore,
  });
  final String name;
  final int value;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(child: Text(name, style: ZText.name)),
        ZStepper(
          value: '$value',
          lessLabel: 'Fewer reps, ${name.toLowerCase()}',
          moreLabel: 'More reps, ${name.toLowerCase()}',
          onLess: onLess,
          onMore: onMore,
        ),
      ],
    ),
  );
}
