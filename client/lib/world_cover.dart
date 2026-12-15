part of 'main.dart';

class _ReadingCover extends StatelessWidget {
  const _ReadingCover({required this.title, required this.source, this.photo});

  final String title, source;
  final ImageProvider? photo;

  String _balancedTitle(BuildContext context, TextStyle style, double width) {
    final text = title.trim().replaceAll(RegExp(r'\s+'), ' ');
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 2,
    )..layout();
    try {
      final length = painter.width;
      if (length <= width) return text;
      // Keep native word and punctuation breaks, aiming for a shorter second line.
      painter.layout(maxWidth: math.min(width, length / 1.78));
      if (painter.didExceedMaxLines) painter.layout(maxWidth: width);
      final split = painter.getLineBoundary(const TextPosition(offset: 0)).end;
      final first = text.substring(0, split).trimRight();
      final rest = text.substring(split).trimLeft();
      if (!painter.didExceedMaxLines) return '$first\n$rest';
      // Let CJK break naturally, but never cut an English word halfway.
      if (!rest.contains(' ') || RegExp(r'[\u3400-\u9fff]').hasMatch(rest))
        return text;
      final words = rest.split(' ');
      painter.maxLines = 1;
      var last = '';
      for (final word in words) {
        final next = last.isEmpty ? word : '$last $word';
        painter.text = TextSpan(text: '$next…', style: style);
        painter.layout();
        if (painter.width > width) break;
        last = next;
      }
      return last.isEmpty ? text : '$first\n$last…';
    } finally {
      painter.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final image = photo;
    final color = image == null
        ? const Color(0xff405a4d)
        : const Color(0xfffdfdf5);
    return LayoutBuilder(
      builder: (context, box) {
        final size = (box.maxWidth * .075).clamp(24.0, 34.0).toDouble();
        final bottom = (box.maxHeight * .06).clamp(28.0, 52.0).toDouble();
        final style = _readerSerif(size, height: 1.4, color: color).copyWith(
          letterSpacing: -.02 * size,
          shadows: image == null
              ? null
              : const [
                  Shadow(
                    color: Color(0x4010241b),
                    offset: Offset(0, 2),
                    blurRadius: 12,
                  ),
                ],
        );
        return Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: image == null
                  ? const Color(0xffe5eadf)
                  : const Color(0xff243b2f),
            ),
            if (image != null) ...[
              Image(
                image: image,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
              const ColoredBox(color: Color(0x990d2119)),
            ],
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 32,
                vertical: bottom + 40,
              ),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: box.maxWidth - 64,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Life is unfolding outside.',
                          style: _readerSerif(
                            10,
                            color: color,
                          ).copyWith(letterSpacing: 1),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          _balancedTitle(context, style, box.maxWidth - 64),
                          semanticsLabel: title,
                          textAlign: TextAlign.center,
                          style: style,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              bottom: bottom,
              child: Text(
                source,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  height: 1.6,
                  letterSpacing: .8,
                  color: color,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
