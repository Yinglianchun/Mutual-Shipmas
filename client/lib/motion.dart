part of 'main.dart';

const glide = Cubic(.23, 1, .32, 1);
Duration motion(BuildContext context, int ms) =>
    Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : ms);

class Press extends StatefulWidget {
  final Widget child;
  final double scale;
  const Press({super.key, required this.child, this.scale = .94});
  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool down = false;
  Timer? release;
  final held = Stopwatch();
  void startPress() {
    release?.cancel();
    held
      ..reset()
      ..start();
    hold(true);
  }

  void endPress() {
    final remaining = 65 - held.elapsedMilliseconds;
    if (remaining <= 0) {
      hold(false);
      return;
    }
    release = Timer(Duration(milliseconds: remaining), () => hold(false));
  }

  @override
  void dispose() {
    release?.cancel();
    super.dispose();
  }

  void hold(bool value) {
    if (down != value) setState(() => down = value);
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (_) => startPress(),
    onPointerUp: (_) => endPress(),
    onPointerCancel: (_) => hold(false),
    onPointerMove: (e) {
      if (down && !(Offset.zero & context.size!).contains(e.localPosition))
        hold(false);
    },
    child: AnimatedScale(
      scale: down ? widget.scale : 1,
      duration: motion(context, down ? 75 : 190),
      curve: down ? Curves.easeOut : glide,
      child: widget.child,
    ),
  );
}

// Place a newly sent line at the actual input before it settles in the list.
// The normal bubble keeps its layout, so the avatar, time and old rows stay put.
class _BubbleArrival extends StatefulWidget {
  const _BubbleArrival({
    required this.fresh,
    required this.source,
    required this.text,
    required this.color,
    required this.corners,
    required this.delayReply,
    this.fromChoice = false,
    required this.child,
  });
  final bool fresh, delayReply, fromChoice;
  final Rect? source;
  final String text;
  final Color color;
  final BorderRadius corners;
  final Widget child;

  @override
  State<_BubbleArrival> createState() => _BubbleArrivalState();
}

class _BubbleArrivalState extends State<_BubbleArrival>
    with SingleTickerProviderStateMixin {
  final portal = OverlayPortalController();
  late final clock = AnimationController(vsync: this);
  late final Rect? source = widget.source;
  late final bool delayed = widget.delayReply;
  SpringSimulation? flight;
  late final bool isNew = widget.fresh;
  bool done = false;
  static const _ease = Cubic(.32, .72, 0, 1);

  @override
  void initState() {
    super.initState();
    done = !isNew;
    if (!done) WidgetsBinding.instance.addPostFrameCallback((_) => present());
  }

  void present() {
    if (!mounted) return;
    final start = source;
    final box = _origin(context);
    final scroll = Scrollable.maybeOf(context)?.position;
    if (MediaQuery.disableAnimationsOf(context) ||
        box == null ||
        scroll == null ||
        !scroll.hasContentDimensions) {
      setState(() => done = true);
      return;
    }
    if (start != null &&
        box.height < 110 &&
        (widget.fromChoice || box.width <= start.width) &&
        scroll.extentAfter < scroll.viewportDimension) {
      final end = box.translate(0, -scroll.extentAfter);
      final distance = (start.bottomRight - end.bottomRight).distance;
      // A short trip needs less damping to make the same two-pixel rebound.
      final log = math.log(math.max(2, distance / 2));
      final damping = log / math.sqrt(log * log + math.pi * math.pi);
      flight = SpringSimulation(
        SpringDescription(
          mass: 1,
          stiffness: 232,
          damping: 2 * damping * math.sqrt(232),
        ),
        0,
        1,
        0,
      );
      portal.show();
    }
    clock.duration = Duration(
      milliseconds: flight != null
          ? 455
          : delayed
          ? 440
          : 300,
    );
    clock.forward().then((_) {
      if (!mounted) return;
      if (portal.isShowing) portal.hide();
      setState(() => done = true);
    });
  }

  @override
  void dispose() {
    if (isNew) clock.dispose();
    super.dispose();
  }

  Widget flying(BuildContext context, OverlayChildLayoutInfo info) {
    final start = source!;
    // Another message or a keyboard resize can move this row mid-flight.
    final end = MatrixUtils.transformRect(
      info.childPaintTransform,
      Offset.zero & info.childSize,
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: clock,
          builder: (_, _) {
            final t = clock.value;
            final travel = flight!.x(.455 * t);
            final settle = Curves.easeOut.transform(
              ((t - .78) / .22).clamp(0.0, 1.0),
            );
            final anchor = Offset.lerp(
              start.bottomRight,
              end.bottomRight,
              travel + (1 - travel) * settle,
            )!;
            final fit = glide.transform((t / .34).clamp(0.0, 1.0));
            final width = start.width + (end.width - start.width) * fit;
            final height = start.height + (end.height - start.height) * fit;
            final squeeze = t < 1 / 3
                ? Curves.easeOut.transform(t * 3)
                : 1 -
                      const Cubic(.19, 0, .48, 1).transform(
                        ((t - 1 / 3) / (.90 - 1 / 3)).clamp(0.0, 1.0),
                      );
            final strength = math.min(1.0, end.longestSide / 360) * squeeze;
            final x =
                (1 - fit) *
                    math.min(55.0, math.max(0.0, start.width - end.width)) +
                14;
            return Stack(
              children: [
                Positioned(
                  left: anchor.dx - width,
                  top: anchor.dy - height,
                  width: width,
                  height: height,
                  child: Transform.scale(
                    scaleX: 1 - 18 * strength / width,
                    scaleY: 1 - 4 * strength / height,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: widget.fromChoice
                            ? widget.color
                            : Color.lerp(Colors.white, widget.color, fit),
                        borderRadius: BorderRadius.lerp(
                          BorderRadius.circular(29),
                          widget.corners,
                          fit,
                        ),
                      ),
                      child: Stack(
                        clipBehavior: Clip.hardEdge,
                        children: [
                          Positioned(
                            left: x,
                            top: (height - end.height) / 2 + 9,
                            width: end.width - 28,
                            child: Text(
                              widget.text,
                              style: const TextStyle(
                                fontFamily: 'DM',
                                fontFamilyFallback: _uiFallback,
                                fontSize: 15,
                                height: 1.35,
                                fontWeight: FontWeight.w400,
                                color: ink,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (done || MediaQuery.disableAnimationsOf(context)) return widget.child;
    final content = AnimatedBuilder(
      animation: clock,
      child: widget.child,
      builder: (_, child) {
        if (flight != null) return Opacity(opacity: 0, child: child);
        final t = _ease.transform(
          delayed
              ? ((clock.value * 440 - 140) / 300).clamp(0.0, 1.0)
              : clock.value,
        );
        return Transform.translate(
          offset: Offset(0, 15 * (1 - t)),
          child: Opacity(opacity: t, child: child),
        );
      },
    );
    return source == null
        ? content
        : OverlayPortal.overlayChildLayoutBuilder(
            controller: portal,
            overlayChildBuilder: flying,
            child: content,
          );
  }
}

class Dock extends StatelessWidget {
  final String active;
  final ValueChanged<String> select;
  final bool zh;
  const Dock(this.active, this.select, this.zh, {super.key});
  static const extent = 52.0 + 26.0;
  static const tabs = ['inbox', 'feed', 'world', 'me'];
  List<String> get labels => zh
      ? const ['消息', '好友圈', '资讯', '我的']
      : const ['Chats', 'Moments', 'News', 'Me'];
  @override
  Widget build(BuildContext context) {
    final current = tabs.indexOf(active);
    final duration = motion(context, 230);
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Container(
        width: 286,
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(26),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1a000000),
              offset: Offset(0, 2),
              blurRadius: 10,
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            final unit = c.maxWidth / 274;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: duration,
                  curve: glide,
                  left: 53 * current * unit,
                  top: 6,
                  bottom: 6,
                  width: 115 * unit,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color(0xffe6e6e6),
                      borderRadius: BorderRadius.all(Radius.circular(20)),
                    ),
                  ),
                ),
                for (final (i, key) in tabs.indexed)
                  AnimatedPositioned(
                    key: ValueKey(key),
                    duration: duration,
                    curve: glide,
                    left: (53 * i + (i > current ? 62 : 0)) * unit,
                    width: (i == current ? 115 : 53) * unit,
                    top: 0,
                    bottom: 0,
                    child: _DockTab(
                      tab: key,
                      selected: key == active,
                      label: labels[i],
                      onTap: () => select(key),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DockTab extends StatefulWidget {
  const _DockTab({
    required this.tab,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String tab, label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_DockTab> createState() => _DockTabState();
}

class _DockTabState extends State<_DockTab> {
  bool hovered = false, pressed = false;
  Timer? release;

  void press(bool value) {
    release?.cancel();
    if (pressed != value) setState(() => pressed = value);
  }

  @override
  void dispose() {
    release?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => hovered = true),
        onExit: (_) => setState(() => hovered = false),
        child: Listener(
          onPointerDown: (_) => press(true),
          onPointerCancel: (_) => press(false),
          onPointerUp: (_) {
            release = Timer(
              const Duration(milliseconds: 70),
              () => press(false),
            );
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: AnimatedScale(
              scale: widget.tab == 'feed'
                  ? 1
                  : pressed
                  ? .91
                  : hovered
                  ? 1.045
                  : 1,
              duration: motion(context, pressed ? 90 : 185),
              curve: glide,
              child: ClipRect(
                child: OverflowBox(
                  minWidth: 0,
                  maxWidth: 125,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(
                          end: widget.selected || pressed ? 1.0 : 0.0,
                        ),
                        duration: motion(
                          context,
                          widget.selected || pressed ? 260 : 190,
                        ),
                        curve: glide,
                        builder: (context, t, child) => CustomPaint(
                          size: const Size.square(22),
                          painter: _DockGlyph(widget.tab, t),
                        ),
                      ),
                      AnimatedSize(
                        duration: motion(context, 230),
                        curve: glide,
                        alignment: Alignment.centerLeft,
                        child: widget.selected
                            ? Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: ExcludeSemantics(
                                  child: Text(
                                    widget.label,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontFamily: 'DM',
                                      color: ink,
                                    ),
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockGlyph extends CustomPainter {
  const _DockGlyph(this.tab, this.t);
  final String tab;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2
      ..color = ink;
    switch (tab) {
      case 'inbox':
        Path speech(double x, double y, double r) => Path()
          ..moveTo(x - r * 1.11, y + r * 1.11)
          ..arcTo(
            Rect.fromCircle(center: Offset(x, y), radius: r),
            2.68,
            5.64,
            false,
          )
          ..close();
        final front = speech(11 - 2.9 * t, 11 - 3 * t, 8.25 - 2.05 * t);
        line.strokeWidth = 2 - .18 * t;
        if (t > 0) {
          // Clip behind the first bubble without painting over the moving pill.
          canvas.save();
          canvas.clipPath(
            Path()
              ..fillType = PathFillType.evenOdd
              ..addRect(Offset.zero & size)
              ..addPath(front, Offset.zero),
          );
          canvas.translate(22, 0);
          canvas.scale(-1, 1);
          canvas.drawPath(speech(11 - 3 * t, 11 + 3 * t, 4 + 2.15 * t), line);
          canvas.restore();
        }
        canvas.drawPath(front, line);
      case 'feed':
        if (t > 0) canvas.saveLayer((Offset.zero & size).inflate(3), Paint());
        canvas.save();
        canvas.translate(11, 11);
        line.strokeWidth = 1.9;
        canvas.drawPath(
          Path()
            ..moveTo(0, -9.3)
            ..cubicTo(1.55, -2.85, 2.6, -1.55, 8.9, 0)
            ..cubicTo(2.6, 1.55, 1.55, 2.85, 0, 9.3)
            ..cubicTo(-1.55, 2.85, -2.6, 1.55, -8.9, 0)
            ..cubicTo(-2.6, -1.55, -1.55, -2.85, 0, -9.3)
            ..close(),
          line,
        );
        canvas.restore();
        if (t > 0) {
          line.strokeWidth = 1.55;
          final orbit = Path()
            ..moveTo(2.45, 13.7)
            ..cubicTo(-3.4, 18.65, -.25, 19.1, 5.8, 15.45)
            ..cubicTo(11.9, 11.8, 17.1, 8.5, 21.05, 4.95)
            ..cubicTo(24.85, 1.5, 21.15, 1.85, 17.35, 3.9);
          final arc = orbit.computeMetrics().first;
          final sweep = arc.extractPath(0, arc.length * t);
          // Give the thread a sliver of clearance where it crosses the outline.
          canvas.drawPath(
            sweep,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3.15
              ..blendMode = BlendMode.clear,
          );
          canvas.drawPath(sweep, line);
          canvas.restore();
        }
      case 'world':
        // Unfold the second column and the rolled edge of the paper.
        line.strokeWidth = 1.8;
        final left = 3.5 - 1.8 * t;
        final right = 16.7 + .35 * t;
        canvas.drawPath(
          Path()
            ..moveTo(right + 1.6, 19.4)
            ..lineTo(left + 2.1, 19.4)
            ..quadraticBezierTo(left, 19.4, left, 17.3)
            ..lineTo(left, 4.3)
            ..quadraticBezierTo(left, 2.6, left + 1.7, 2.6)
            ..lineTo(right - 1.7, 2.6)
            ..quadraticBezierTo(right, 2.6, right, 4.3)
            ..lineTo(right, 17.7)
            ..cubicTo(right, 20, 20.3, 20, 20.3, 17.7)
            ..lineTo(20.3, 7.25)
            ..lineTo(right, 7.25),
          line,
        );
        final x = left + 3.2;
        canvas.drawLine(Offset(x, 6.7), Offset(right - 3.2, 6.7), line);
        line.strokeWidth = 1.55;
        for (final y in [11.0, 15.0]) {
          canvas.drawLine(Offset(x + 5.1 * t, y), Offset(right - 3.2, y), line);
        }
        if (t > 0) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x - .65, 10.2, 3.85 * t, 5.6),
              const Radius.circular(.65),
            ),
            Paint()..color = ink,
          );
        }
      case 'me':
        canvas.drawCircle(Offset(11 - 1.9 * t, 6.5 - .7 * t), 4, line);
        canvas.drawPath(
          Path()
            ..moveTo(3.5, 19.5)
            ..lineTo(3.5, 18.3)
            ..cubicTo(3.5, 14.8, 6.7 - t, 13, 11 - t, 13)
            ..cubicTo(15.3 - t, 13, 18.5, 14.8, 18.5, 18.3)
            ..lineTo(18.5, 19.5)
            ..close(),
          line,
        );
        if (t > 0) {
          line.strokeWidth = 1.8 * t;
          canvas.drawLine(
            const Offset(16.5, 5.6),
            Offset(16.5 + 2 * t, 5.6 - 2 * t),
            line,
          );
          canvas.drawLine(
            const Offset(17.3, 9),
            Offset(17.3 + 2.7 * t, 9),
            line,
          );
        }
    }
  }

  @override
  bool shouldRepaint(_DockGlyph old) => old.tab != tab || old.t != t;
}

class PageMotion extends StatefulWidget {
  final String page, tab;
  final Widget child;
  const PageMotion({
    super.key,
    required this.page,
    required this.tab,
    required this.child,
  });
  @override
  State<PageMotion> createState() => _PageMotionState();
}

class _PageMotionState extends State<PageMotion>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(vsync: this, value: 1)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted)
        setState(() => previous = null);
    });
  PageMotion? previous;
  int direction = 0;
  @override
  void didUpdateWidget(PageMotion old) {
    super.didUpdateWidget(old);
    if (old.page == widget.page) return;
    direction =
        (Dock.tabs.indexOf(widget.tab) - Dock.tabs.indexOf(old.tab)).sign;
    final profile = widget.page == 'profile' || old.page == 'profile';
    if (direction == 0 && !profile) {
      const subpages = ['plaza', 'requests'];
      if (subpages.contains(widget.page)) direction = 1;
      if (subpages.contains(old.page)) direction = -1;
    }
    if (MediaQuery.disableAnimationsOf(context) ||
        (direction == 0 && !profile)) {
      previous = null;
      controller.stop();
      return;
    }
    previous = old;
    controller.duration = Duration(milliseconds: direction == 0 ? 245 : 255);
    controller.forward(from: 0);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Widget layer(
    PageMotion view, {
    double offset = 0,
    double scale = 1,
    double opacity = 1,
    bool inert = false,
  }) {
    return IgnorePointer(
      key: ValueKey(view.page),
      ignoring: inert,
      child: ExcludeSemantics(
        excluding: inert,
        child: FractionalTranslation(
          translation: Offset(offset, 0),
          child: Transform.scale(
            scale: scale,
            child: Opacity(
              opacity: opacity,
              child: ColoredBox(color: paper, child: view.child),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) {
      final old = previous;
      final t = controller.value;
      final progress = Curves.easeOutCubic.transform(t);
      final layers = <Widget>[];
      if (old == null) {
        layers.add(layer(widget));
      } else if (direction != 0) {
        layers.add(
          layer(old, offset: -direction * .33 * progress, inert: true),
        );
        layers.add(layer(widget, offset: direction * (1 - progress)));
      } else {
        final entering = widget.page == 'profile';
        final z = entering ? t : 1 - t;
        final scale = 1 + .14 * (1 - Curves.easeOutCubic.transform(z));
        final alpha = Curves.easeOut.transform((z / .68).clamp(0.0, 1.0));
        layers.add(layer(entering ? old : widget, inert: entering));
        layers.add(
          layer(
            entering ? widget : old,
            scale: scale,
            opacity: alpha,
            inert: !entering,
          ),
        );
      }
      return ClipRect(
        child: Stack(fit: StackFit.expand, children: layers),
      );
    },
  );
}
