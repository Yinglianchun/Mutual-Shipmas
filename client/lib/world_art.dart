part of 'main.dart';

bool _webStory(Obj article) =>
    article['topic'] == 'web' ||
    (article['id'] as String?)?.startsWith('news-') == true ||
    (article['id'] as String?)?.startsWith('web-') == true;

String _storyPhotoUrl(_Library lib, String id) => Uri.base
    .resolve(
      '/news-images/${Uri.encodeComponent(lib.id)}/${Uri.encodeComponent(id)}',
    )
    .toString();

enum _PhotoSize { lead, tile, history }

class _StoryPhoto extends StatelessWidget {
  const _StoryPhoto(this.lib, this.a, this.size);
  final _Library lib;
  final Obj a;
  final _PhotoSize size;

  Widget _wideFrame(Widget frame) {
    final pixels = frame is RawImage ? frame.image : null;
    final ratio = pixels == null ? 1.9 : pixels.width / pixels.height;
    // A centered landscape crop cuts faces and titles off portrait covers.
    if (pixels != null && ratio < 1.2) {
      return AspectRatio(
        aspectRatio: 1.8,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ImageFiltered(
              imageFilter: ImageFilter.blur(
                sigmaX: 18,
                sigmaY: 18,
                tileMode: TileMode.clamp,
              ),
              child: frame,
            ),
            const ColoredBox(color: Color(0x24000000)),
            RawImage(image: pixels, fit: BoxFit.contain),
          ],
        ),
      );
    }
    return AspectRatio(aspectRatio: ratio.clamp(1.45, 2.0), child: frame);
  }

  @override
  Widget build(BuildContext context) {
    final id = a['id'] as String;
    if (!id.startsWith('web-') && !id.startsWith('news-')) {
      return const SizedBox.shrink();
    }

    final side = switch (size) {
      _PhotoSize.tile => 86.0,
      _PhotoSize.history => 68.0,
      _ => null,
    };
    final photo = Image.network(
      _storyPhotoUrl(lib, id),
      width: side ?? double.infinity,
      height: side,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
      frameBuilder: (context, image, frame, _) {
        // Keep the gutter inside the loaded frame so text can use the whole row.
        if (frame == null) return const SizedBox.shrink();
        return Padding(
          padding: side == null
              ? const EdgeInsets.only(bottom: 8)
              : const EdgeInsets.only(left: 14),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(side == null ? 18 : 9),
            child: size == _PhotoSize.lead
                ? Stack(
                    children: [
                      _wideFrame(image),
                      const Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: 48,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x00fcfcfb), _paperWhite],
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : image,
          ),
        );
      },
    );
    if (MediaQuery.disableAnimationsOf(context)) return photo;
    return AnimatedSize(
      alignment: side == null ? Alignment.topCenter : Alignment.centerRight,
      duration: Duration(milliseconds: side == null ? 240 : 180),
      curve: Curves.easeOutCubic,
      child: photo,
    );
  }
}

class _StoryArt extends StatelessWidget {
  const _StoryArt(this.a, {required this.height, this.section});
  final String? section;
  final Obj a;
  final double height;
  @override
  Widget build(BuildContext context) {
    final art = ClipRRect(
      borderRadius: BorderRadius.circular(height < 100 ? 11 : 17),
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(double.infinity, height),
          painter: _Print(a['id'], a['topic']),
        ),
      ),
    );
    if (section == null || MediaQuery.disableAnimationsOf(context)) return art;
    return Hero(
      tag: (section, a['id']),
      curve: const Cubic(.23, .78, .21, 1),
      reverseCurve: const Cubic(.49, .01, .76, .55),
      createRectTween: (begin, end) => RectTween(begin: begin, end: end),
      child: art,
    );
  }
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
    // Draw the grain in batches. A cover changes size every frame during a flight.
    final grain = List.generate(8, (_) => <Offset>[]);
    for (int i = 0; i < (w * h * .028).ceil(); i++) {
      final brightness = (random.nextDouble() * 4).floor();
      final point = Offset(random.nextDouble() * w, random.nextDouble() * h);
      grain[brightness * 2 + (random.nextDouble() > .5 ? 1 : 0)].add(point);
    }
    final noise = Paint()..strokeCap = StrokeCap.round;
    for (final (index, points) in grain.indexed) {
      noise
        ..strokeWidth = (index.isEven ? .3 : .9) * (dark ? 1 : .7)
        ..color = color.withValues(
          alpha: ((index ~/ 2) + .5) * .25 * (topic == 'space' ? .7 : .19),
        );
      c.drawPoints(PointMode.points, points, noise);
    }
  }
}
