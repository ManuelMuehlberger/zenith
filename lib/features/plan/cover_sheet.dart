import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../domain/cover_spec.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/cover.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import 'plan_controller.dart';

const _tile = 88.0;
const _perRow = 3;
const _dot = 46.0;
const _thumbnail = 48.0;

/// The corner of a choice, smaller than a cover of [_tile] has elsewhere.
const _tileCorner = 16.0;

/// Six styles in rows of three and five colours, shown at once behind the sheet.
void showCoverSheet(BuildContext context, PlanController controller) =>
    unawaited(
      showZSheet<void>(
        context,
        title: 'Cover',
        builder: (_) => ListenableBuilder(
          listenable: controller,
          builder: (context, _) => _Content(controller),
        ),
        bottom: (sheet) =>
            ZButton('Done', onPressed: () => Navigator.of(sheet).pop()),
      ),
    );

class _Content extends StatelessWidget {
  const _Content(this.controller);
  final PlanController controller;

  @override
  Widget build(BuildContext context) {
    final plan = controller.plan;
    final exercises = plan.cover.exercises;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        for (var first = 0; first < CoverStyle.values.length; first += _perRow)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 14),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              runSpacing: 14,
              children: [
                for (final style in CoverStyle.values.skip(first).take(_perRow))
                  _StyleTile(
                    CoverSpec(
                      style: style,
                      color: plan.color,
                      exercises: exercises,
                    ),
                    selected: plan.coverImage == null && style == plan.style,
                    onTap: () => controller.setStyle(style),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 14,
            children: [
              for (final color in CoverColor.values)
                _ColorDot(
                  color,
                  selected: color == plan.color,
                  onTap: () => controller.setColor(color),
                ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        _PictureRow(controller),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// "Your own picture", or the chosen one with "Change" and "Remove".
class _PictureRow extends StatelessWidget {
  const _PictureRow(this.controller);
  final PlanController controller;

  Future<void> _choose(BuildContext context) async {
    if (!await controller.choosePicture() && context.mounted) {
      showZNote(context, "Couldn't use this picture");
    }
  }

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final plan = controller.plan;
    final row = BoxDecoration(
      color: z.fill,
      borderRadius: const BorderRadius.all(Radius.circular(ZSize.cardCorner)),
    );
    if (plan.coverImage == null) {
      return ZTap(
        label: 'Your own picture',
        corner: ZSize.cardCorner,
        onTap: () => unawaited(_choose(context)),
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: row,
          child: Row(
            spacing: 14,
            children: [
              Expanded(
                child: Text(
                  'Your own picture',
                  style: ZText.label.copyWith(color: z.ink),
                ),
              ),
              ZGlyph(ZIcon.picture, size: 22, color: z.ink),
            ],
          ),
        ),
      );
    }
    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: row,
      // The buttons go below the picture when large text needs the room.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 14,
        runSpacing: 8,
        children: [
          Semantics(
            label: 'Your own picture',
            image: true,
            child: WorkoutCover(plan.cover, size: _thumbnail),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              // Each on its own, or a screen reader reads them as one.
              Semantics(
                container: true,
                child: ZSmallButton(
                  'Change',
                  kind: ZSmallKind.raised,
                  onFill: true,
                  onPressed: () => unawaited(_choose(context)),
                ),
              ),
              Semantics(
                container: true,
                child: ZSmallButton(
                  'Remove',
                  kind: ZSmallKind.raised,
                  onFill: true,
                  onPressed: controller.removePicture,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StyleTile extends StatelessWidget {
  const _StyleTile(this.spec, {required this.selected, required this.onTap});
  final CoverSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final name = styleName(spec.style);
    return ZTap(
      label: name,
      selected: selected,
      corner: _tileCorner,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: _tile),
        child: IntrinsicWidth(
          child: Column(
            spacing: 12,
            children: [
              CustomPaint(
                painter: _Outline(
                  selected ? z.ink : z.ink.withValues(alpha: 0.12),
                  selected ? z.card : null,
                  _tileCorner,
                ),
                child: WorkoutCover(spec, size: _tile, corner: _tileCorner),
              ),
              Text(
                name,
                style: ZText.small.copyWith(
                  color: z.ink,
                  fontVariations: selected ? ZText.label.fontVariations : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot(this.color, {required this.selected, required this.onTap});
  final CoverColor color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final look = context.art.covers.looks[color.index];
    return ZTap(
      label: color.name,
      selected: selected,
      corner: _dot / 2,
      onTap: onTap,
      child: CustomPaint(
        painter: selected ? _Outline(z.ink, z.card, _dot / 2) : null,
        foregroundPainter: selected ? null : _Inset(z.grabber),
        child: Container(
          width: _dot,
          height: _dot,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: look.background,
            gradient: color == CoverColor.steel
                ? look.gradientLike(z.steel)
                : look.gradient,
          ),
        ),
      ),
    );
  }
}

/// Behind a shape: with [gap] the mark of the chosen one, 3 of the gap colour
/// and 3 of [color] around it, else a hairline of [color].
class _Outline extends CustomPainter {
  const _Outline(this.color, this.gap, this.corner);
  final Color color;
  final Color? gap;
  final double corner;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(corner),
    );
    final between = gap;
    if (between == null) {
      canvas.drawRRect(shape.inflate(1), Paint()..color = color);
      return;
    }
    canvas
      ..drawRRect(shape.inflate(6), Paint()..color = color)
      ..drawRRect(shape.inflate(3), Paint()..color = between);
  }

  @override
  bool shouldRepaint(_Outline old) =>
      color != old.color || gap != old.gap || corner != old.corner;
}

/// The hairline along the inside of a colour that is not chosen.
class _Inset extends CustomPainter {
  const _Inset(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawCircle(
    size.center(Offset.zero),
    size.width / 2 - 0.5,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color,
  );

  @override
  bool shouldRepaint(_Inset old) => color != old.color;
}
