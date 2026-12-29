import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/profile.dart';
import '../../domain/weight_lifted.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/lifted/lifted_picture.dart';
import '../../ui/surfaces.dart';
import 'insight_card.dart';
import 'insights_data.dart';

/// The height of the picture. A larger title adds room above it.
const _pictureHeight = 180.0;
const _titleTop = 14.0;

/// All that was lifted in the timeframe, as block letters in water that has a
/// ripple for each workout, week or month.
class WeightLiftedCard extends StatelessWidget {
  const WeightLiftedCard({
    required this.parts,
    required this.unit,
    required this.onTap,
    super.key,
  });

  /// The kg of each part, oldest first. Not empty.
  final List<double> parts;
  final WeightUnit unit;
  final VoidCallback onTap;

  /// The card of [data], null when no weight was lifted in its timeframe.
  static WeightLiftedCard? of(InsightsData data, VoidCallback onTap) {
    final parts = weightLiftedParts(
      data.workouts,
      today: data.today,
      frame: data.frame,
    );
    return parts.isEmpty
        ? null
        : WeightLiftedCard(parts: parts, unit: data.unit, onTap: onTap);
  }

  @override
  Widget build(BuildContext context) {
    final kg = parts.fold<double>(0, (sum, part) => sum + part);
    final number = numberText(weightIn(kg, unit).round());
    final line = ZText.label.fontSize! * ZText.label.height!;
    final grown = max(
      0.0,
      MediaQuery.textScalerOf(context).scale(ZText.label.fontSize!) *
              ZText.label.height! -
          line,
    );
    return Semantics(
      label: 'Weight lifted, $number ${unit.name}',
      button: true,
      onTap: onTap,
      excludeSemantics: true,
      child: ZCard(
        onTap: onTap,
        surface: ZSurface.night,
        padding: EdgeInsets.zero,
        child: SizedBox(
          height: _pictureHeight + grown,
          child: Stack(
            fit: StackFit.expand,
            children: [
              LayoutBuilder(
                builder: (context, room) => _Picture((
                  text: number,
                  parts: parts,
                  width: room.maxWidth,
                  height: _pictureHeight + grown,
                  top: grown,
                  ratio: MediaQuery.devicePixelRatioOf(context),
                  tones: context.art.lifted,
                )),
              ),
              Positioned(
                left: ZSize.cardPadding,
                right: ZSize.cardPadding,
                top: _titleTop,
                child: _Title(unit.name),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.unit);
  final String unit;

  @override
  Widget build(BuildContext context) {
    final style = ZText.label.copyWith(color: context.z.onNight);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Expanded(child: Text('Weight lifted', style: style, maxLines: 1)),
        Text(unit, style: style),
        CardArrow(context.z.onNight),
      ],
    );
  }
}

/// Keeps the drawn picture until something in it changes, so that nothing is
/// worked out while the page scrolls or the card moves in.
class _Picture extends StatefulWidget {
  const _Picture(this.picture);
  final LiftedPicture picture;

  @override
  State<_Picture> createState() => _PictureState();
}

class _PictureState extends State<_Picture> {
  late ui.Image _image = drawLiftedPicture(widget.picture);

  static bool _same(LiftedPicture a, LiftedPicture b) =>
      a.text == b.text &&
      a.width == b.width &&
      a.height == b.height &&
      a.top == b.top &&
      a.ratio == b.ratio &&
      a.tones == b.tones &&
      listEquals(a.parts, b.parts);

  @override
  void didUpdateWidget(_Picture old) {
    super.didUpdateWidget(old);
    if (_same(old.picture, widget.picture)) return;
    _image.dispose();
    _image = drawLiftedPicture(widget.picture);
  }

  @override
  void dispose() {
    _image.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RawImage(
    image: _image,
    fit: BoxFit.fill,
    filterQuality: FilterQuality.medium,
  );
}
