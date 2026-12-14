part of 'main.dart';

class _StoryArt extends StatelessWidget {
  const _StoryArt(this.a, {required this.height});
  final Obj a;
  final double height;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height < 100 ? 11 : 17),
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size(double.infinity, height),
        painter: _Print(a['id'], a['topic']),
      ),
    ),
  );
}

// Small procedural bookplates. They are illustrations, never copies of the linked photographs.
class _Print extends CustomPainter {
  const _Print(this.id, this.topic);
  final String id, topic;
  @override
  bool shouldRepaint(_Print old) => old.id != id;
  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    final seed = id.codeUnits.fold(0, (a, b) => a + b);
    final random = math.Random(seed);
    final dark = topic == 'space' || topic == 'nature';
    final color = dark ? const Color(0xfffbf9f6) : const Color(0xff282927);
    const papers = {
      'space': Color(0xff17191d),
      'nature': Color(0xff253637),
      'history': Color(0xffdfd9cc),
      'science': Color(0xffd7dfe6),
      'arts': Color(0xffe4d4ce),
    };
    c.drawRect(rect, Paint()..color = papers[topic] ?? grey);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8
      ..color = color;
    final cx = w * .5, cy = h * .5;
    if (topic == 'space') {
      final x = id == 'voyager' ? w * .685 : w * .32;
      final dot = Offset(x, h * .45);
      c.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment(-.52, .76),
            end: Alignment(.58, -.68),
            colors: [
              Color(0x00000000),
              Color(0x183f4854),
              Color(0x26ad9b88),
              Color(0x068090a4),
              Color(0x55dbc8b4),
              Color(0x05e3dece),
            ],
            stops: [0, .24, .42, .61, .73, 1],
          ).createShader(rect),
      );
      if (id == 'voyager') {
        c.drawCircle(
          dot,
          16,
          Paint()
            ..shader = const RadialGradient(
              colors: [Color(0x9c97c7e7), Color(0x0097c7e7)],
            ).createShader(Rect.fromCircle(center: dot, radius: 16)),
        );
        c.drawCircle(dot, 2.3, Paint()..color = const Color(0xffdaf0ff));
      } else {
        for (var i = 0; i < 13; i++) {
          c.drawCircle(
            Offset(cx * .96, cy),
            h * (.13 + i * .013),
            pen..color = color.withValues(alpha: 1 - i * .074),
          );
        }
        c.drawCircle(Offset(w * .78, h * .25), 3, Paint()..color = color);
      }
    } else if (topic == 'nature' || topic == 'arts') {
      final freq = (seed % 5 + 3) * .5;
      for (int i = 0; i < 45; i++) {
        final path = Path();
        for (int j = 0; j <= 100; j++) {
          final u = j * .01;
          final v =
              .51 +
              .22 * math.sin(u * freq * 2 + i * .035) +
              .09 * math.cos(u * freq * 3 - i * .03) +
              .009 * i;
          if (j == 0) {
            path.moveTo(u * w, v * h);
          } else {
            path.lineTo(u * w, v * h);
          }
        }
        c.drawPath(path, pen..color = color.withValues(alpha: .74 - i * .013));
      }
      c.drawCircle(Offset(w * .68, h * .21), h * .075, Paint()..color = color);
    } else if (topic == 'science') {
      c.translate(cx, cy);
      for (int i = 0; i < 27; i++) {
        c.rotate(math.pi / 27);
        c.drawOval(
          Rect.fromCenter(
            center: Offset(h * .07, 0),
            width: h * .82,
            height: h * (.22 + (seed % 4) * .05),
          ),
          pen..color = color.withValues(alpha: .62),
        );
      }
      c.drawCircle(Offset.zero, h * .048, Paint()..color = color);
      c.translate(cx, cy);
    } else {
      for (int i = 0; i < 15; i++) {
        final x = w * .52 - i * 1.4;
        final y = h * .54 + i * 1.15;
        final radius = h * (.42 - i * .014);
        final path = Path()
          ..moveTo(x - radius, h)
          ..lineTo(x - radius, y)
          ..arcTo(
            Rect.fromCircle(center: Offset(x, y), radius: radius),
            math.pi,
            math.pi,
            false,
          )
          ..lineTo(x + radius, h);
        c.drawPath(path, pen..color = color.withValues(alpha: .65));
      }
    }
    final noise = Paint();
    for (int i = 0; i < (w * h * .028).ceil(); i++) {
      final bright = random.nextDouble();
      noise.color = color.withValues(
        alpha: bright * (topic == 'space' ? .7 : .19),
      );
      c.drawCircle(
        Offset(random.nextDouble() * w, random.nextDouble() * h),
        random.nextDouble() * (dark ? .61 : .43),
        noise,
      );
    }
  }
}
