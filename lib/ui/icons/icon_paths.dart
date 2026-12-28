// Written by scripts/generate_icons.py from
// docs/design/data/icons.json. Do not edit by hand.

part of '../icons.dart';

final _back = _Art(
  Path()
    ..moveTo(15, 5)
    ..lineTo(8, 12)
    ..lineTo(15, 19),
  width: 2.4,
);
final _next = _Art(
  Path()
    ..moveTo(9, 5)
    ..lineTo(16, 12)
    ..lineTo(9, 19),
  width: 2.4,
);
final _down = _Art(
  Path()
    ..moveTo(7, 10)
    ..lineTo(12, 15)
    ..lineTo(17, 10),
  width: 2.4,
);
final _arrowUp = _Art(
  Path()
    ..moveTo(12, 19)
    ..lineTo(12, 5)
    ..moveTo(6, 11)
    ..lineTo(12, 5)
    ..lineTo(18, 11),
);
final _arrowDown = _Art(
  Path()
    ..moveTo(12, 5)
    ..lineTo(12, 19)
    ..moveTo(6, 13)
    ..lineTo(12, 19)
    ..lineTo(18, 13),
);
final _add = _Art(
  Path()
    ..moveTo(12, 5)
    ..lineTo(12, 19)
    ..moveTo(5, 12)
    ..lineTo(19, 12),
);
final _less = _Art(
  Path()
    ..moveTo(5, 12)
    ..lineTo(19, 12),
);
final _close = _Art(
  Path()
    ..moveTo(6, 6)
    ..lineTo(18, 18)
    ..moveTo(18, 6)
    ..lineTo(6, 18),
);
final _check = _Art(
  Path()
    ..moveTo(5, 12.5)
    ..lineTo(10, 17.5)
    ..lineTo(19, 7),
);
final _minimise = _Art(
  Path()
    ..moveTo(5, 9)
    ..lineTo(12, 16)
    ..lineTo(19, 9),
);
final _moreHorizontal = _Art(
  Path()
    ..moveTo(5, 12)
    ..lineTo(5.01, 12)
    ..moveTo(12, 12)
    ..lineTo(12.01, 12)
    ..moveTo(19, 12)
    ..lineTo(19.01, 12),
  width: 3.4,
);
final _moreVertical = _Art(
  Path(),
  fill: Path()
    ..addOval(Rect.fromCircle(center: const Offset(12, 5), radius: 2.4))
    ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 2.4))
    ..addOval(Rect.fromCircle(center: const Offset(12, 19), radius: 2.4)),
);
final _home = _Art(
  Path()
    ..moveTo(4, 11)
    ..lineTo(12, 4)
    ..lineTo(20, 11)
    ..lineTo(20, 20)
    ..lineTo(14, 20)
    ..lineTo(14, 14)
    ..lineTo(10, 14)
    ..lineTo(10, 20)
    ..lineTo(4, 20)
    ..close(),
);
final _workouts = _Art(
  Path()
    ..moveTo(3, 10)
    ..lineTo(3, 14)
    ..moveTo(6, 7)
    ..lineTo(6, 17)
    ..moveTo(18, 7)
    ..lineTo(18, 17)
    ..moveTo(21, 10)
    ..lineTo(21, 14)
    ..moveTo(6, 12)
    ..lineTo(18, 12),
);
final _insights = _Art(
  Path()
    ..moveTo(5, 20)
    ..lineTo(5, 13)
    ..moveTo(12, 20)
    ..lineTo(12, 4)
    ..moveTo(19, 20)
    ..lineTo(19, 9),
);
final _search = _Art(
  Path()
    ..moveTo(10.5, 4)
    ..addOval(Rect.fromCircle(center: const Offset(10.5, 10.5), radius: 6.5))
    ..moveTo(15.5, 15.5)
    ..lineTo(20, 20),
);
final _info = _Art(
  Path()
    ..moveTo(12, 4)
    ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 8))
    ..moveTo(12, 11)
    ..lineTo(12, 16)
    ..moveTo(12, 8)
    ..lineTo(12.01, 8),
);
final _edit = _Art(
  Path()
    ..moveTo(5, 19)
    ..lineTo(6, 15)
    ..lineTo(16, 5)
    ..lineTo(19, 8)
    ..lineTo(9, 18)
    ..close(),
);
final _delete = _Art(
  Path()
    ..moveTo(5, 7)
    ..lineTo(19, 7)
    ..moveTo(9, 7)
    ..lineTo(9, 4)
    ..lineTo(15, 4)
    ..lineTo(15, 7)
    ..moveTo(7, 7)
    ..lineTo(8, 20)
    ..lineTo(16, 20)
    ..lineTo(17, 7),
);
final _folder = _Art(
  Path()
    ..moveTo(3, 7)
    ..lineTo(3, 18)
    ..arcToPoint(
      const Offset(5, 20),
      radius: const Radius.elliptical(2, 2),
      clockwise: false,
    )
    ..lineTo(19, 20)
    ..arcToPoint(
      const Offset(21, 18),
      radius: const Radius.elliptical(2, 2),
      clockwise: false,
    )
    ..lineTo(21, 9)
    ..arcToPoint(
      const Offset(19, 7),
      radius: const Radius.elliptical(2, 2),
      clockwise: false,
    )
    ..lineTo(12, 7)
    ..lineTo(10, 4)
    ..lineTo(5, 4)
    ..arcToPoint(
      const Offset(3, 6),
      radius: const Radius.elliptical(2, 2),
      clockwise: false,
    )
    ..close(),
);
final _swap = _Art(
  Path()
    ..moveTo(4, 8)
    ..lineTo(19, 8)
    ..moveTo(15, 4)
    ..lineTo(19, 8)
    ..lineTo(15, 12)
    ..moveTo(20, 16)
    ..lineTo(5, 16)
    ..moveTo(9, 12)
    ..lineTo(5, 16)
    ..lineTo(9, 20),
);
final _drag = _Art(
  Path()
    ..moveTo(5, 9)
    ..lineTo(19, 9)
    ..moveTo(5, 15)
    ..lineTo(19, 15),
);
final _duplicate = _Art(
  Path()
    ..moveTo(9, 9)
    ..lineTo(20, 9)
    ..lineTo(20, 20)
    ..lineTo(9, 20)
    ..close()
    ..moveTo(5, 15)
    ..lineTo(4, 15)
    ..lineTo(4, 4)
    ..lineTo(15, 4)
    ..lineTo(15, 5),
);
final _cover = _Art(
  Path()
    ..moveTo(4, 4)
    ..lineTo(20, 4)
    ..lineTo(20, 20)
    ..lineTo(4, 20)
    ..close()
    ..moveTo(4, 15)
    ..lineTo(9, 10)
    ..lineTo(14, 15)
    ..moveTo(12, 13)
    ..lineTo(15, 10)
    ..lineTo(20, 15),
);
final _picture = _Art(
  Path()
    ..moveTo(4, 5)
    ..lineTo(20, 5)
    ..lineTo(20, 19)
    ..lineTo(4, 19)
    ..close()
    ..moveTo(4, 16)
    ..lineTo(9, 11)
    ..lineTo(13, 15)
    ..lineTo(16, 12)
    ..lineTo(20, 16)
    ..moveTo(15.5, 8.5)
    ..lineTo(15.51, 8.5),
);
final _turn = _Art(
  Path()
    ..moveTo(4, 12)
    ..cubicTo(4, 8, 20, 8, 20, 12)
    ..cubicTo(20, 15, 15, 16, 12, 16)
    ..moveTo(15, 13)
    ..lineTo(12, 16)
    ..lineTo(15, 19),
);
final _expand = _Art(
  Path()
    ..moveTo(14, 5)
    ..lineTo(19, 5)
    ..lineTo(19, 10)
    ..moveTo(10, 19)
    ..lineTo(5, 19)
    ..lineTo(5, 14)
    ..moveTo(19, 5)
    ..lineTo(13.5, 10.5)
    ..moveTo(5, 19)
    ..lineTo(10.5, 13.5),
);
final _figure = _Art(
  Path()
    ..moveTo(12, 2)
    ..arcToPoint(
      const Offset(12, 6.4),
      radius: const Radius.elliptical(2.2, 2.2),
      largeArc: true,
      clockwise: false,
    )
    ..arcToPoint(
      const Offset(12, 2),
      radius: const Radius.elliptical(2.2, 2.2),
      largeArc: true,
      clockwise: false,
    )
    ..moveTo(5.5, 14)
    ..lineTo(8, 9.2)
    ..lineTo(16, 9.2)
    ..lineTo(18.5, 14)
    ..moveTo(9, 9.2)
    ..lineTo(9.5, 15)
    ..lineTo(9, 22)
    ..moveTo(15, 9.2)
    ..lineTo(14.5, 15)
    ..lineTo(15, 22)
    ..moveTo(9.5, 15)
    ..lineTo(14.5, 15),
);
final _waves = _Art(
  Path()
    ..moveTo(2, 13)
    ..cubicTo(5.5, 13, 6, 6, 10, 6)
    ..cubicTo(14, 6, 14.5, 11, 17.5, 11)
    ..cubicTo(20.5, 11, 20.5, 8, 22, 6)
    ..moveTo(2, 19)
    ..cubicTo(5.5, 19, 6, 13, 10, 13)
    ..cubicTo(14, 13, 14.5, 18, 17.5, 18)
    ..cubicTo(20.5, 18, 20.5, 15, 22, 13),
);
final _list = _Art(
  Path()
    ..moveTo(5, 7)
    ..lineTo(19, 7)
    ..moveTo(5, 12)
    ..lineTo(19, 12)
    ..moveTo(5, 17)
    ..lineTo(14, 17),
);
final _warmUp = _Art(
  Path()
    ..moveTo(5, 18)
    ..cubicTo(11, 18, 13, 6, 19, 6),
);
final _windDown = _Art(
  Path()
    ..moveTo(5, 6)
    ..cubicTo(11, 6, 13, 18, 19, 18),
);
final _barbell = _Art(
  Path(),
  fill: Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0.5, 11, 23, 2),
        const Radius.circular(1),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.2, 3.5, 3, 17),
        const Radius.circular(1.2),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(6.9, 6.5, 2.2, 11),
        const Radius.circular(1),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(17.8, 3.5, 3, 17),
        const Radius.circular(1.2),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(14.9, 6.5, 2.2, 11),
        const Radius.circular(1),
      ),
    ),
);
final _dumbbell = _Art(
  Path(),
  fill: Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(7, 10.6, 10, 2.8),
        const Radius.circular(0.6),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(2.6, 5.5, 5.6, 13),
        const Radius.circular(1.8),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(15.8, 5.5, 5.6, 13),
        const Radius.circular(1.8),
      ),
    ),
  turn: -45,
);
final _machine = _Art(
  Path(),
  fill: Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(2.5, 2, 2, 20),
        const Radius.circular(1),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(19.5, 2, 2, 20),
        const Radius.circular(1),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(2.5, 2, 19, 2),
        const Radius.circular(1),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(11.2, 3, 1.6, 6),
        const Radius.circular(0.5),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(6.5, 8, 11, 2.7),
        const Radius.circular(0.8),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(6.5, 11.5, 11, 2.7),
        const Radius.circular(0.8),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(6.5, 15, 11, 2.7),
        const Radius.circular(0.8),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(6.5, 18.5, 11, 2.7),
        const Radius.circular(0.8),
      ),
    ),
);
final _cable = _Art(
  Path()
    ..moveTo(15, 1.9)
    ..addOval(Rect.fromCircle(center: const Offset(15, 4.5), radius: 2.6))
    ..moveTo(17.6, 5)
    ..lineTo(17.6, 12.5)
    ..moveTo(17.6, 12.5)
    ..lineTo(13.7, 18.5)
    ..lineTo(21.5, 18.5)
    ..close(),
  fill: Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(2, 1.5, 2.4, 21),
        const Radius.circular(1),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(2, 1.5, 12, 2.4),
        const Radius.circular(1),
      ),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(12.6, 17.4, 10, 2.8),
        const Radius.circular(1.4),
      ),
    ),
);
final _bodyweight = _Art(
  Path(),
  fill: Path()
    ..moveTo(12, 1.2)
    ..addOval(Rect.fromCircle(center: const Offset(12, 4), radius: 2.8))
    ..moveTo(8.2, 7.8)
    ..lineTo(15.8, 7.8)
    ..arcToPoint(
      const Offset(18, 10),
      radius: const Radius.elliptical(2.2, 2.2),
    )
    ..lineTo(18, 15.2)
    ..arcToPoint(
      const Offset(15.8, 15.2),
      radius: const Radius.elliptical(1.1, 1.1),
    )
    ..lineTo(15.8, 10.8)
    ..lineTo(15.3, 10.8)
    ..lineTo(15.3, 21)
    ..arcToPoint(
      const Offset(12.7, 21),
      radius: const Radius.elliptical(1.3, 1.3),
    )
    ..lineTo(12.7, 15.5)
    ..lineTo(11.3, 15.5)
    ..lineTo(11.3, 21)
    ..arcToPoint(
      const Offset(8.7, 21),
      radius: const Radius.elliptical(1.3, 1.3),
    )
    ..lineTo(8.7, 10.8)
    ..lineTo(8.2, 10.8)
    ..lineTo(8.2, 15.2)
    ..arcToPoint(
      const Offset(6, 15.2),
      radius: const Radius.elliptical(1.1, 1.1),
    )
    ..lineTo(6, 10)
    ..arcToPoint(
      const Offset(8.2, 7.8),
      radius: const Radius.elliptical(2.2, 2.2),
    )
    ..close(),
);
final _mood1 = _Art(
  Path()
    ..moveTo(8.5, 8.6)
    ..lineTo(8.5, 10)
    ..moveTo(15.5, 8.6)
    ..lineTo(15.5, 10)
    ..moveTo(8, 17)
    ..quadraticBezierTo(12, 12.5, 16, 17),
);
final _mood2 = _Art(
  Path()
    ..moveTo(8.5, 8.6)
    ..lineTo(8.5, 10)
    ..moveTo(15.5, 8.6)
    ..lineTo(15.5, 10)
    ..moveTo(8, 16.4)
    ..quadraticBezierTo(12, 14, 16, 16.4),
);
final _mood3 = _Art(
  Path()
    ..moveTo(8.5, 8.6)
    ..lineTo(8.5, 10)
    ..moveTo(15.5, 8.6)
    ..lineTo(15.5, 10)
    ..moveTo(8, 15.5)
    ..lineTo(16, 15.5),
);
final _mood4 = _Art(
  Path()
    ..moveTo(8.5, 8.6)
    ..lineTo(8.5, 10)
    ..moveTo(15.5, 8.6)
    ..lineTo(15.5, 10)
    ..moveTo(8, 14.6)
    ..quadraticBezierTo(12, 17.4, 16, 14.6),
);
final _mood5 = _Art(
  Path()
    ..moveTo(8.5, 8.6)
    ..lineTo(8.5, 10)
    ..moveTo(15.5, 8.6)
    ..lineTo(15.5, 10)
    ..moveTo(7.5, 13.8)
    ..quadraticBezierTo(12, 19.4, 16.5, 13.8),
);

_Art _iconArt(ZIcon icon) => switch (icon) {
  ZIcon.back => _back,
  ZIcon.next => _next,
  ZIcon.down => _down,
  ZIcon.arrowUp => _arrowUp,
  ZIcon.arrowDown => _arrowDown,
  ZIcon.add => _add,
  ZIcon.less => _less,
  ZIcon.close => _close,
  ZIcon.check => _check,
  ZIcon.minimise => _minimise,
  ZIcon.moreHorizontal => _moreHorizontal,
  ZIcon.moreVertical => _moreVertical,
  ZIcon.home => _home,
  ZIcon.workouts => _workouts,
  ZIcon.insights => _insights,
  ZIcon.search => _search,
  ZIcon.info => _info,
  ZIcon.edit => _edit,
  ZIcon.delete => _delete,
  ZIcon.folder => _folder,
  ZIcon.swap => _swap,
  ZIcon.drag => _drag,
  ZIcon.duplicate => _duplicate,
  ZIcon.cover => _cover,
  ZIcon.picture => _picture,
  ZIcon.turn => _turn,
  ZIcon.expand => _expand,
  ZIcon.figure => _figure,
  ZIcon.waves => _waves,
  ZIcon.list => _list,
  ZIcon.warmUp => _warmUp,
  ZIcon.windDown => _windDown,
};

_Art _equipmentArt(Equipment equipment) => switch (equipment) {
  Equipment.barbell => _barbell,
  Equipment.dumbbell => _dumbbell,
  Equipment.machine => _machine,
  Equipment.cable => _cable,
  Equipment.bodyweight => _bodyweight,
};

/// 1 to 5, each with its word.
final _moods = [
  ('Bad', _mood1),
  ('Not great', _mood2),
  ('Okay', _mood3),
  ('Good', _mood4),
  ('Great', _mood5),
];
