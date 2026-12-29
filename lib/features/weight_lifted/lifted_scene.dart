import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../domain/lifted_report.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/lifted/lifted_field.dart';
import '../../ui/lifted/lifted_picture.dart';
import 'lifted_hill.dart';
import 'lifted_wall.dart';

/// What was tapped: a block, a row or a period.
sealed class LiftedPick {
  const LiftedPick();
}

@immutable
class BlockPick extends LiftedPick {
  const BlockPick(this.id);
  final String id;

  @override
  bool operator ==(Object other) => other is BlockPick && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

@immutable
class RowPick extends LiftedPick {
  const RowPick(this.layer);
  final MountainLayer layer;

  @override
  bool operator ==(Object other) => other is RowPick && other.layer == layer;
  @override
  int get hashCode => layer.hashCode;
}

@immutable
class PeriodPick extends LiftedPick {
  const PeriodPick(this.index);
  final int index;

  @override
  bool operator ==(Object other) => other is PeriodPick && other.index == index;
  @override
  int get hashCode => index;
}

/// One state of the card with the place of everything in it. The painter only
/// draws it or goes from one to the next.
class LiftedScene {
  LiftedScene(
    this.report, {
    required this.width,
    required this.scaler,
    required this.unit,
    this.pick,
  }) {
    final line = ZText.label.fontSize! * ZText.label.height!;
    top = max(
      0,
      scaler.scale(ZText.label.fontSize!) * ZText.label.height! - line,
    );
    final under = scaler.scale(ZText.label.fontSize!) * ZText.label.height!;
    lineTop = top + 168;
    wall = Rect.fromLTRB(
      11,
      lineTop + under + 14,
      width - 9,
      lineTop + under + 14 + _wallHeight,
    );
    foot = wall.bottom;
    height = foot + max(44, under + 20);
    if (report.long) {
      hill = LiftedHill(
        report,
        width: width,
        foot: foot,
        height: _wallHeight * 0.68,
        sun: Offset(width * 0.23, wall.top + 132),
        radius: 118,
      );
    } else {
      blocks = wallBlocks(report, wall);
    }
  }

  static const _wallHeight = 352.0;

  final LiftedReport report;
  final double width;
  final TextScaler scaler;
  final WeightUnit unit;
  final LiftedPick? pick;

  /// The room above for a title that grew.
  late final double top;

  /// Where the line below the number begins.
  late final double lineTop;
  late final Rect wall;

  /// Where the wall and the hill stand, and below them the names.
  late final double foot;
  late final double height;
  List<WallBlock> blocks = const [];
  LiftedHill? hill;

  bool get day => report.long;

  LiftedScene picked(LiftedPick? pick) =>
      LiftedScene(report, width: width, scaler: scaler, unit: unit, pick: pick);

  WallBlock? get _block => switch (pick) {
    BlockPick(:final id) => blocks.where((one) => one.id == id).firstOrNull,
    _ => null,
  };

  LiftedPeriod? get _period => switch (pick) {
    PeriodPick(:final index) => report.periods.elementAtOrNull(index),
    _ => null,
  };

  bool isPicked(WallBlock block) => switch (pick) {
    BlockPick(:final id) => block.id == id,
    RowPick(:final layer) => block.layer == layer,
    _ => false,
  };

  double get kg => switch (pick) {
    BlockPick() => _block?.kg ?? 0,
    RowPick(:final layer) => report.layerKg(layer),
    PeriodPick() => _period?.kg ?? 0,
    null => report.kg,
  };

  String get number => numberText(weightIn(kg, unit).round());

  /// What the number is of.
  String get title => switch (pick) {
    BlockPick() => _blockName(_block!),
    RowPick(:final layer) => layer.label,
    PeriodPick() => periodText(
      _period!.period.from,
      _period!.period.to,
      _period!.period.unit,
    ),
    null => switch (report.frame) {
      Timeframe.all => 'Since ${monthName(report.from)} ${report.from.year}',
      final frame => 'Last ${frame.label}',
    },
  };

  static String _blockName(WallBlock block) => block.exercises.length == 1
      ? block.exercises.single.exercise.name
      : '${block.exercises.length} more exercises';

  /// The line below the number.
  String get line => switch (pick) {
    BlockPick() ||
    RowPick() => '${(kg / report.kg * 100).round()}% of the weight',
    PeriodPick() => _from(_period!.days.length),
    null => _change ?? _from(report.workouts.length),
  };

  /// Workouts without weight are not among them.
  static String _from(int workouts) => 'from ${countText(workouts, 'workout')}';

  String? get _change {
    final change = report.change;
    if (change == null) return null;
    final since = report.frame == Timeframe.all
        ? 'the start'
        : monthName(report.from);
    if (change == 0) return 'Same as at the start';
    return '${change > 0 ? '+' : '−'}${change.abs()}% since $since';
  }

  /// Everything for a screen reader.
  String get spoken => [
    'Weight lifted',
    title,
    '$number ${unit.name}',
    line,
    if (pick == null)
      for (final layer in MountainLayer.values)
        if (report.layerKg(layer) case final kg when kg > 0)
          '${layer.label} ${numberText(weightIn(kg, unit).round())}',
  ].join(', ');

  /// All that a step of a screen reader goes through.
  List<LiftedPick> get choices => day
      ? [for (var i = 0; i < report.periods.length; i++) PeriodPick(i)]
      : [
          for (final block in blocks)
            if (block.exercises.isNotEmpty) BlockPick(block.id),
        ];

  /// Where the water moves from.
  Offset? get pickedAt {
    final own = blocks.where(isPicked);
    if (own.isEmpty) return null;
    return own
        .map((one) => one.rect)
        .reduce((a, b) => a.expandToInclude(b))
        .center;
  }

  static List<double> _kgParts(LiftedScene scene) {
    final ids = switch (scene.pick) {
      BlockPick() => {
        for (final one in scene._block!.exercises) one.exercise.id,
      },
      _ => null,
    };
    return scene.report.parts(
      (exercise) => switch (scene.pick) {
        RowPick(:final layer) => layerOf(exercise) == layer,
        _ => ids?.contains(exercise.id) ?? true,
      },
    );
  }

  /// One ripple for each workout or week, and a large one from a chosen block.
  List<Drop> _drops(List<double> parts) {
    final from = pickedAt;
    final most = parts.fold(0.0, max);
    final reach = from == null ? 205.0 : 150.0;
    return [
      for (final (i, kg) in parts.indexed)
        (
          x: width * (i.isOdd ? 0.22 : 0.8),
          y: height - 60 - (height - 190) * i / max(1, parts.length - 1),
          radius: reach * pow(kg / most, 1 / 3),
        ),
      if (from != null) (x: from.dx, y: from.dy, radius: 310.0),
    ];
  }

  /// The water with the number, see [drawLiftedPicture].
  ({LiftedPicture picture, List<LetterInk> around, List<Drop> drops}) water(
    double ratio,
    LiftedTones tones,
  ) {
    final parts = _kgParts(this);
    return (
      picture: (
        text: number,
        parts: parts.isEmpty ? const [1] : parts,
        width: width,
        height: height,
        top: top,
        ratio: ratio,
        tones: tones,
      ),
      drops: _drops(parts),
      around: [
        for (final WallBlock(:rect) in blocks)
          if (rect.width > 24 && rect.height > 24)
            (
              left: rect.left + 2,
              top: rect.top + 2,
              right: rect.right + 8,
              bottom: rect.bottom + 10,
            ),
      ],
    );
  }
}
