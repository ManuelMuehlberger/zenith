import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../domain/session.dart';
import '../../domain/stores.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/dashes.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/second_ticker.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';
import 'deck_art.dart';
import 'deck_swipe.dart';
import 'home_deck.dart';
import 'home_words.dart';
import 'plan_hold_sheet.dart';

/// A workout to start, to continue or to look back at, with its cover over the
/// whole card. A tap on the card opens it, holding it shows its [held]
/// actions.
class DeckCard extends StatefulWidget {
  const DeckCard({
    required this.workout,
    required this.now,
    required this.onOpen,
    required this.onAction,
    this.held,
    super.key,
  });
  final DeckWorkout workout;
  final Clock now;
  final VoidCallback onOpen;

  /// The button, see [DeckWorkout.action].
  final VoidCallback onAction;

  /// Null for a card that stands for no workout plan.
  final PlanActions? held;

  static const double _side = 20;

  /// Room for the picture and the buttons on it.
  static const double _artHeight = 248;

  @override
  State<DeckCard> createState() => _DeckCardState();
}

class _DeckCardState extends State<DeckCard> {
  /// The exercises are shown in place of the picture.
  var _listed = false;

  /// Where holding is left to the buttons.
  final _buttonRow = GlobalKey();

  CoverColor get _color => widget.workout.cover.color;

  @override
  void didUpdateWidget(DeckCard old) {
    super.didUpdateWidget(old);
    final workout = widget.workout;
    // The place in the deck may have another workout now.
    final same =
        workout.action == old.workout.action &&
        workout.plan?.id == old.workout.plan?.id;
    if (!same || workout.rows.isEmpty) _listed = false;
  }

  @override
  Widget build(BuildContext context) {
    final moment = widget.workout.moment;
    final rest = moment is NextSetMoment ? moment.rest : null;
    if (rest == null) return _card(context, null);
    return SecondTicker(
      anchor: rest.endsAt,
      now: widget.now,
      builder: (context) => _card(context, _shareOf(rest)),
    );
  }

  /// What is left of [rest], null once it is over.
  double? _shareOf(RestTimer rest) {
    final left = rest.endsAt.difference(widget.now());
    if (left <= Duration.zero) return null;
    final whole = rest.endsAt.difference(rest.startedAt);
    return (left.inMilliseconds / whole.inMilliseconds).clamp(0.0, 1.0);
  }

  Widget _card(BuildContext context, double? restLeft) {
    final workout = widget.workout;
    final usual = workout.note;
    final note = usual == null || restLeft == null
        ? usual
        : 'Then ${midSentence(usual)}';
    final card = ZCard(
      workout: workout.cover.color,
      padding: const EdgeInsets.only(top: 18),
      onTap: widget.onOpen,
      semanticLabel: workout.name,
      actions: _actions,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: DeckCard._side),
            child: _head(context, note),
          ),
          // Cards are as high as the highest, so the picture takes the rest.
          Expanded(child: _body(context, restLeft)),
        ],
      ),
    );
    return widget.held == null ? card : _holdable(context, card);
  }

  Map<CustomSemanticsAction, VoidCallback>? get _actions {
    final held = widget.held;
    if (held == null) return null;
    return {
      const CustomSemanticsAction(label: editPlanLabel): held.edit,
      const CustomSemanticsAction(label: deletePlanLabel): held.delete,
    };
  }

  Widget _holdable(BuildContext context, Widget card) => RawGestureDetector(
    excludeFromSemantics: true,
    gestures: {
      _CardHold: GestureRecognizerFactoryWithHandlers<_CardHold>(
        () => _CardHold(_buttonRow),
        (recognizer) => recognizer.onLongPress = () {
          unawaited(HapticFeedback.mediumImpact());
          showPlanHoldSheet(
            context,
            name: widget.workout.name,
            actions: widget.held!,
          );
        },
      ),
    },
    child: card,
  );

  Widget _head(BuildContext context, String? note) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // The card already has the name as its label.
      ExcludeSemantics(
        child: _WholeWords(
          child: Text(
            widget.workout.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ZText.title,
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.3),
          ),
        ),
      ),
      if (note != null) Text(note, style: ZText.small),
    ],
  );

  Widget _body(BuildContext context, double? restLeft) {
    final time = ZMotion.calm(context) ? Duration.zero : ZMotion.note;
    return Stack(
      children: [
        Positioned.fill(
          top: 10,
          child: AnimatedOpacity(
            opacity: _listed ? 0 : 1,
            duration: time,
            child: DeckArt(
              workout: widget.workout,
              restLeft: restLeft,
              swipe: DeckSwipe.of(context),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: DeckCard._artHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AnimatedSwitcher(
                duration: time,
                child: _listed ? _list(context) : const SizedBox.shrink(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
                child: _buttons(context),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// With the colour of the card around a light [button], see [CardTones.rim].
  Widget _rimmed(BuildContext context, Widget button) {
    final CardTones(:rim, :looks) = context.art.cards;
    if (rim == 0 || _color == CoverColor.orange) return button;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: const StadiumBorder(),
        shadows: [
          BoxShadow(color: looks[_color.index].flat, spreadRadius: rim),
        ],
      ),
      child: button,
    );
  }

  Widget _buttons(BuildContext context) => Row(
    key: _buttonRow,
    spacing: 8,
    children: [
      Expanded(
        child: _rimmed(
          context,
          ZButton(
            widget.workout.action.label,
            onDark: _color == CoverColor.night,
            onOrange: _color == CoverColor.orange,
            onPressed: widget.onAction,
          ),
        ),
      ),
      if (widget.workout.rows.isNotEmpty)
        _rimmed(
          context,
          _ListButton(
            open: _listed,
            color: _color,
            onTap: () => setState(() => _listed = !_listed),
          ),
        ),
    ],
  );

  Widget _list(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in widget.workout.rows)
          _Line(child: _exercise(context, row)),
        if (widget.workout.footer case final footer?)
          _Line(
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(footer, style: ZText.small),
            ),
          ),
      ],
    ),
  );

  Widget _exercise(BuildContext context, CardRow row) {
    final name = Text(
      row.name,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: ZText.name,
    );
    // From 130% text on, beside each other leaves too little of the name (TY7).
    final below = hasLargeText(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: below
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  name,
                  Text(row.amount, style: ZText.small),
                ],
              ),
            )
          : Row(
              spacing: 10,
              children: [
                Expanded(child: name),
                Text(row.amount, softWrap: false, style: ZText.small),
              ],
            ),
    );
  }
}

/// Holding the card, but not [except]: a button that is held a while and let
/// go still does what it says.
class _CardHold extends LongPressGestureRecognizer {
  _CardHold(this.except);
  final GlobalKey except;

  @override
  bool isPointerAllowed(PointerDownEvent event) {
    final box = except.currentContext?.findRenderObject() as RenderBox?;
    if (box != null &&
        box.paintBounds.contains(box.globalToLocal(event.position))) {
      return false;
    }
    return super.isPointerAllowed(event);
  }
}

/// Turns between the picture and the exercises, round beside the main button.
class _ListButton extends StatelessWidget {
  const _ListButton({
    required this.open,
    required this.color,
    required this.onTap,
  });
  final bool open;

  /// Of the card.
  final CoverColor color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final (ground, ink) = switch (color) {
      CoverColor.night => (z.paper, z.onPaper),
      CoverColor.orange => (z.onPaper, z.paper),
      _ => (z.ink, z.onSelected),
    };
    return ZTap(
      label: open ? 'Hide the exercises' : 'Show the exercises',
      onTap: onTap,
      corner: ZSize.button / 2,
      onDark: color == CoverColor.night,
      child: Container(
        width: ZSize.button,
        height: ZSize.button,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: ground),
        child: ZGlyph(open ? ZIcon.close : ZIcon.list, color: ink),
      ),
    );
  }
}

/// Draws a text smaller when its longest word is wider than the room, so that
/// no word breaks. A LayoutBuilder cannot do it below the deck's
/// IntrinsicHeight.
class _WholeWords extends SingleChildRenderObjectWidget {
  const _WholeWords({required Widget super.child});

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderWholeWords();
}

class _RenderWholeWords extends RenderProxyBox {
  /// How much wider than the room the text is laid out, 1 or more.
  double _excess(double width) =>
      math.max(1, child!.getMinIntrinsicWidth(double.infinity) / width);

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) {
    final excess = _excess(width);
    return child!.getMaxIntrinsicHeight(width * excess) / excess;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final excess = _excess(constraints.maxWidth);
    final size = child!.getDryLayout(
      BoxConstraints(maxWidth: constraints.maxWidth * excess),
    );
    return constraints.constrain(size / excess);
  }

  @override
  void performLayout() {
    final excess = _excess(constraints.maxWidth);
    child!.layout(
      BoxConstraints(maxWidth: constraints.maxWidth * excess),
      parentUsesSize: true,
    );
    size = constraints.constrain(child!.size / excess);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final scale = 1 / _excess(constraints.maxWidth);
    transform.scaleByDouble(scale, scale, 1, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final transform = Matrix4.identity();
    applyPaintTransform(child!, transform);
    layer = context.pushTransform(
      needsCompositing,
      offset,
      transform,
      super.paint,
      oldLayer: layer as TransformLayer?,
    );
  }
}

/// A row below a thin line in the text colour of the card.
class _Line extends StatelessWidget {
  const _Line({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final color = DefaultTextStyle.of(context).style.color!;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: DeckCard._side),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: color.withValues(alpha: 0.2))),
      ),
      child: child,
    );
  }
}

/// The last card of the deck: a workout without a plan.
class EmptyWorkoutCard extends StatelessWidget {
  const EmptyWorkoutCard({required this.onTap, super.key});
  final VoidCallback onTap;

  static const double width = 160;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return ZTap(
      label: 'Empty workout',
      onTap: onTap,
      corner: ZSize.cardCorner,
      child: CustomPaint(
        painter: ZDashes(z.dashed),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 10,
            children: [
              ZGlyph(ZIcon.add, size: 28, color: z.ink),
              Text(
                'Empty workout',
                textAlign: TextAlign.center,
                style: ZText.name.copyWith(color: z.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
