part of 'main.dart';

class WorkCover extends StatelessWidget {
  final String ownerId;
  final int cover;
  const WorkCover(this.ownerId, this.cover, {super.key});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.infinite, painter: _WorkPrint(ownerId, cover));
}

class _WorkPrint extends CustomPainter {
  final String owner;
  final int cover;
  const _WorkPrint(this.owner, this.cover);

  @override
  bool shouldRepaint(_WorkPrint old) =>
      owner != old.owner || cover != old.cover;

  @override
  void paint(Canvas c, Size size) {
    if (size.isEmpty) return;
    c.save();
    c.clipRect(Offset.zero & size);
    // Keep the square motif centered and extend the scenery into wide margins.
    final unit = size.shortestSide / 100;
    c.translate(size.width / 2, size.height / 2);
    c.scale(unit);
    c.translate(-50, -50);
    const cream = 0xfffaf3df, dark = 0xff283641, gold = 0xffe5ad62;
    final brush = Paint();
    void bg(int color) => c.drawColor(Color(color), BlendMode.srcOver);
    void cut(int color, Path path) =>
        c.drawPath(path, brush..color = Color(color));
    void disk(int color, double x, double y, double r) =>
        c.drawCircle(Offset(x, y), r, brush..color = Color(color));
    void strip(int color, double x, double y, double w, double h) =>
        c.drawRect(Rect.fromLTWH(x, y, w, h), brush..color = Color(color));

    switch ((owner, cover % 3)) {
      case ('rue', 0):
        bg(0xffdbdfca);
        c.translate(49, 51);
        c.rotate(.45);
        cut(
          0xff31564b,
          Path()
            ..moveTo(0, -45)
            ..quadraticBezierTo(-52, 4, 0, 33)
            ..quadraticBezierTo(43, 4, 0, -45),
        );
        cut(
          0xff759078,
          Path()
            ..moveTo(0, -45)
            ..quadraticBezierTo(43, 4, 0, 33),
        );
        strip(0xff31564b, -1.4, 27, 2.8, 26);
        for (double y = -14; y <= 22; y += 12) {
          cut(
            0xffdbdfca,
            Path()
              ..moveTo(0, y)
              ..lineTo(-17, y - 11)
              ..lineTo(0, y + 2)
              ..lineTo(15, y - 13),
          );
        }
      case ('rue', 1):
        bg(0xff35464e);
        c.translate(50, 50);
        for (var i = 0; i < 5; i++) {
          cut(
            cream,
            Path()
              ..moveTo(0, 6)
              ..quadraticBezierTo(-28, -15, -8, -41)
              ..quadraticBezierTo(14, -35, 0, 6),
          );
          c.rotate(1.256637);
        }
        disk(gold, 0, 0, 10);
      case ('rue', 2):
        bg(0xfff0dfbf);
        c.translate(44, 34);
        c.rotate(-.38);
        for (final color in [0xffab5139, 0xffce8052]) {
          cut(
            color,
            Path()
              ..moveTo(0, 0)
              ..cubicTo(9, 33, 53, 62, 38, 21)
              ..quadraticBezierTo(35, 10, 0, 0),
          );
          cut(
            0xfff0dfbf,
            Path()
              ..moveTo(6, 7)
              ..lineTo(36, 28)
              ..lineTo(8, 6),
          );
          disk(0xff6a392b, 6, 4, 6);
          c.scale(-1, 1);
        }
      case ('echo', 0):
        bg(0xffc4755e);
        strip(dark, 45, -50, 10, 80);
        disk(dark, 50, 52, 35);
        disk(cream, 50, 52, 30);
        strip(dark, 47, 29, 5, 26);
        strip(dark, 49, 50, 20, 5);
        disk(0xffc4755e, 50, 52, 4);
      case ('echo', 1):
        bg(0xff9db7bb);
        for (double x = -70; x < 190; x += 14) {
          for (double y = 0; y < 120; y += 31) {
            final top = y + x % 23;
            cut(
              cream,
              Path()
                ..moveTo(x, top)
                ..lineTo(x - 8, top + 19)
                ..lineTo(x - 11, top + 19),
            );
          }
        }
        cut(
          dark,
          Path()
            ..moveTo(-100, -60)
            ..lineTo(200, -60)
            ..lineTo(200, -31)
            ..lineTo(-100, 89),
        );
        strip(dark, 19, 30, 10, 90);
        strip(0xffcf6642, 55, 17, 3, 16);
        disk(0xffcf6642, 56.5, 46, 15);
        strip(gold, 52, 60, 9, 18);
      case ('echo', 2):
        bg(0xffd8ac91);
        disk(cream, 69, 29, 16);
        strip(0xff506c78, -100, 66, 300, 60);
        strip(dark, 34, 29, 8, 20);
        strip(cream, 25, 41, 43, 17);
        for (double x = 30; x < 65; x += 10) {
          strip(dark, x, 45, 6, 6);
        }
        cut(
          dark,
          Path()
            ..moveTo(10, 55)
            ..lineTo(91, 55)
            ..lineTo(73, 70)
            ..lineTo(20, 70),
        );
        strip(cream, 8, 77, 51, 2);
        strip(cream, 43, 83, 35, 1);
      case (_, 0):
        bg(0xffbdc9c9);
        disk(cream, 69, 31, 18);
        cut(
          0xff879c99,
          Path()
            ..moveTo(-100, 130)
            ..lineTo(200, 22)
            ..lineTo(200, 150)
            ..lineTo(-100, 150),
        );
        cut(
          dark,
          Path()
            ..moveTo(8, 66)
            ..lineTo(32, 49)
            ..quadraticBezierTo(33, 25, 15, 14)
            ..quadraticBezierTo(45, 18, 49, 42)
            ..quadraticBezierTo(72, 44, 96, 20)
            ..quadraticBezierTo(83, 49, 59, 53)
            ..lineTo(65, 59)
            ..lineTo(42, 56)
            ..lineTo(19, 76)
            ..lineTo(25, 60),
        );
      case (_, 1):
        bg(0xff70919c);
        strip(0xff426475, -100, 74, 300, 35);
        strip(0xff37505d, 68, -50, 6, 200);
        for (final (x, y, r) in const [
          (38.0, 50.0, 16.0),
          (84.0, 29.0, 7.0),
          (56.0, 84.0, 6.0),
          (12.0, 15.0, 5.0),
        ]) {
          c.save();
          c.translate(x, y);
          c.scale(r);
          cut(
            cream,
            Path()
              ..moveTo(.24, -1.85)
              ..cubicTo(.16, -1.26, -1, -.83, -1, 0)
              ..cubicTo(-1, 1.4, 1, 1.27, 1, 0)
              ..quadraticBezierTo(1, -.5, .24, -1.85),
          );
          disk(0xffaac4ca, .12, .16, .56);
          c.restore();
        }
      case (_, _):
        bg(dark);
        disk(gold, 73, 24, 11);
        strip(0xff596372, -100, 45, 300, 55);
        for (final x in [18.0, 66.0]) {
          cut(
            cream,
            Path()
              ..moveTo(43, 45)
              ..lineTo(x - 15, 100)
              ..lineTo(x - 6, 100)
              ..lineTo(46, 45),
          );
        }
        strip(dark, 31, 29, 29, 23);
        strip(gold, 35, 33, 21, 8);
        disk(cream, 38, 47, 2);
        disk(cream, 53, 47, 2);
    }
    c.restore();
  }
}
