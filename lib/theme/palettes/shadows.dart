import 'package:material_ui/material_ui.dart';

/// The only shadows of the app (SZ2).
// policy: allow-public-api redesign contract
abstract final class ZShadows {
  // Moves to ZArt.
  static const header = [
    BoxShadow(color: Color(0x14141515), offset: Offset(0, 2), blurRadius: 10),
  ];
  // Moves to ZArt.
  static const note = [
    BoxShadow(color: Color(0x4D141515), offset: Offset(0, 8), blurRadius: 24),
  ];
  // Moves to ZArt.
  static const largeCover = [
    BoxShadow(color: Color(0x3D141515), offset: Offset(0, 8), blurRadius: 18),
  ];
  // Moves to ZArt.
  static const stackedCard = [
    BoxShadow(color: Color(0x24141515), offset: Offset(0, -3), blurRadius: 14),
  ];
  // Moves to ZArt.
  static const folderPocket = [
    BoxShadow(color: Color(0x2E141515), offset: Offset(0, -4), blurRadius: 14),
  ];

  /// Around a gold mark on a dark ground, and below the gold circle on Home
  /// (CO7).
  static const goldGlow = [BoxShadow(color: Color(0x99F3D48E), blurRadius: 10)];
  static const goldCircle = [
    BoxShadow(color: Color(0x47B48228), offset: Offset(0, 2), blurRadius: 10),
  ];
  // Moves to ZArt.
  static const medal = [
    BoxShadow(color: Color(0x38141515), offset: Offset(0, 8), blurRadius: 16),
  ];
}

/// The shadows. On dark they are black and stronger, or nobody would see them.
@immutable
// policy: allow-public-api a palette of ZArt.
class ShadowTones {
  const ShadowTones({
    required this.header,
    required this.note,
    required this.largeCover,
    required this.stackedCard,
    required this.folderPocket,
    required this.medal,
    required this.openCard,
    required this.liftedRow,
    required this.coverButton,
    required this.smallCover,
  });

  static const light = ShadowTones(
    header: ZShadows.header,
    note: ZShadows.note,
    largeCover: ZShadows.largeCover,
    stackedCard: ZShadows.stackedCard,
    folderPocket: ZShadows.folderPocket,
    medal: ZShadows.medal,
    openCard: [
      BoxShadow(
        color: Color.from(
          alpha: .25,
          red: 0x14 / 255,
          green: 0x15 / 255,
          blue: 0x15 / 255,
        ),
        offset: Offset(0, 8),
        blurRadius: 22,
      ),
    ],
    liftedRow: [
      BoxShadow(
        color: Color.from(
          alpha: .28,
          red: 0x14 / 255,
          green: 0x15 / 255,
          blue: 0x15 / 255,
        ),
        offset: Offset(0, 10),
        blurRadius: 26,
      ),
    ],
    coverButton: [
      BoxShadow(
        color: Color.from(
          alpha: .3,
          red: 0x14 / 255,
          green: 0x15 / 255,
          blue: 0x15 / 255,
        ),
        offset: Offset(0, 2),
        blurRadius: 8,
      ),
    ],
    smallCover: [
      BoxShadow(
        color: Color.from(
          alpha: .2,
          red: 0x14 / 255,
          green: 0x15 / 255,
          blue: 0x15 / 255,
        ),
        offset: Offset(0, 4),
        blurRadius: 10,
      ),
    ],
  );

  static const dark = ShadowTones(
    header: [
      BoxShadow(color: Color(0x66000000), offset: Offset(0, 2), blurRadius: 10),
    ],
    note: [
      BoxShadow(color: Color(0x99000000), offset: Offset(0, 8), blurRadius: 24),
    ],
    largeCover: [
      BoxShadow(color: Color(0x80000000), offset: Offset(0, 8), blurRadius: 18),
    ],
    stackedCard: [
      BoxShadow(
        color: Color(0x73000000),
        offset: Offset(0, -3),
        blurRadius: 14,
      ),
    ],
    folderPocket: [
      BoxShadow(
        color: Color(0x80000000),
        offset: Offset(0, -4),
        blurRadius: 14,
      ),
    ],
    medal: [
      BoxShadow(color: Color(0x80000000), offset: Offset(0, 8), blurRadius: 16),
    ],
    openCard: [
      BoxShadow(color: Color(0x99000000), offset: Offset(0, 8), blurRadius: 22),
    ],
    liftedRow: [
      BoxShadow(
        color: Color(0x99000000),
        offset: Offset(0, 10),
        blurRadius: 26,
      ),
    ],
    coverButton: [
      BoxShadow(color: Color(0x80000000), offset: Offset(0, 2), blurRadius: 8),
    ],
    smallCover: [
      BoxShadow(color: Color(0x59000000), offset: Offset(0, 4), blurRadius: 10),
    ],
  );

  final List<BoxShadow> header,
      note,
      largeCover,
      stackedCard,
      folderPocket,
      medal;

  /// The open card of a running workout, and a row that is being moved.
  final List<BoxShadow> openCard, liftedRow;

  /// The button on the cover of a workout, and the cover on its progress.
  final List<BoxShadow> coverButton, smallCover;
}
