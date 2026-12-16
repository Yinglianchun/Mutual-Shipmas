part of 'main.dart';

// One outline throughout the cycle. The photo stretches into a meridian and
// the headline and columns bend into parallels, then settle back into print.
class _NewsIcon extends StatefulWidget {
  const _NewsIcon();
  @override
  State<_NewsIcon> createState() => _NewsIconState();
}

class _NewsIconState extends State<_NewsIcon>
    with SingleTickerProviderStateMixin {
  late final loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2700),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      loop.reset();
    } else if (!loop.isAnimating) {
      loop.repeat();
    }
  }

  @override
  void dispose() {
    loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: const Size.square(80),
      painter: _NewsIconPainter(loop),
    ),
  );
}

class _NewsIconPainter extends CustomPainter {
  _NewsIconPainter(this.loop) : super(repaint: loop);
  final AnimationController loop;

  @override
  void paint(Canvas canvas, Size size) {
    // Skip the flash on a cache hit, without pausing at the loop seam.
    if (loop.isAnimating &&
        (loop.lastElapsedDuration?.inMilliseconds ?? 0) < 120)
      return;
    final angle = loop.value * math.pi * 2;
    final wave = (1 - math.cos(angle)) / 2;
    final t = wave * wave * (3 - 2 * wave);
    final swing = math.sin(angle);
    double mix(double page, double globe) => page + (globe - page) * t;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2.8
      ..color = _pageInk;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2 - 2 * math.sin(2 * angle));
    canvas.rotate(-.14 * swing + .19 * t);
    final body = RRect.fromLTRBXY(
      -29,
      mix(-25, -29),
      mix(19, 29),
      mix(25, 29),
      mix(5, 29),
      mix(5, 29),
    );
    // The rolled edge rounds out into the far rim of the globe.
    if (t < 1) {
      final rim = RRect.fromLTRBXY(
        mix(-18, -29),
        mix(-13, -29),
        29,
        mix(25, 29),
        mix(5, 29),
        mix(5, 29),
      );
      canvas.drawRRect(rim, line);
    }
    canvas.drawRRect(body, Paint()..color = _paperWhite);
    canvas.drawRRect(body, line);

    final x = mix(-14, 0);
    final y = mix(4, 0);
    final rx = mix(7, 14 + 5 * swing);
    final ry = mix(9, 29);
    final tile = RRect.fromLTRBXY(
      x - rx,
      y - ry,
      x + rx,
      y + ry,
      mix(1.6, rx),
      mix(1.6, ry),
    );
    canvas.drawRRect(
      tile,
      Paint()..color = Color.lerp(_pageInk, _paperWhite, t)!,
    );
    canvas.drawRRect(tile, line..strokeWidth = 2.3);

    void parallel(
      double left,
      double right,
      double top,
      double latitude,
      double bend,
      double weight,
    ) {
      final edge = math.sqrt(29 * 29 - latitude * latitude);
      final height = mix(top, latitude);
      canvas.drawPath(
        Path()
          ..moveTo(mix(left, -edge), height)
          ..quadraticBezierTo(0, height + bend * t, mix(right, edge), height),
        line..strokeWidth = mix(weight, 2.3),
      );
    }

    parallel(-20, 10, -15, -14, 7, 3.6);
    parallel(0, 10, -2, 0, 0, 2.6);
    parallel(0, 7, 10, 14, -7, 2.6);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NewsIconPainter old) => old.loop != loop;
}

class _ToTop extends StatelessWidget {
  const _ToTop({
    required this.visible,
    required this.zh,
    required this.onTap,
    this.dock = false,
  });
  final bool visible, zh, dock;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Positioned(
    bottom: (dock ? Dock.extent : 0) + 14,
    right: 16,
    child: IgnorePointer(
      ignoring: !visible,
      child: AnimatedScale(
        scale: visible ? 1 : 0,
        duration: motion(context, visible ? 235 : 145),
        curve: visible ? Curves.easeOutBack : Curves.easeOutCubic,
        child: _WindowPress(
          child: Material(
            color: const Color(0xf5f7f8f4),
            shape: const CircleBorder(side: BorderSide(color: Colors.white)),
            shadowColor: const Color(0x33405047),
            elevation: 6,
            child: IconButton(
              onPressed: onTap,
              tooltip: zh ? '回到顶部' : 'Back to top',
              icon: const Icon(
                Icons.arrow_upward_rounded,
                color: _pageInk,
                size: 21,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

// The three panes remain mounted together. Each owns its scroll position.
class _NewsList extends StatefulWidget {
  const _NewsList({
    super.key,
    required this.zh,
    required this.padding,
    required this.children,
    this.dock = true,
  });
  final bool zh, dock;
  final EdgeInsets padding;
  final List<Widget> children;
  @override
  State<_NewsList> createState() => _NewsListState();
}

class _NewsListState extends State<_NewsList> {
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void top() {
    if (!scroll.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      scroll.jumpTo(0);
    } else {
      scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 480),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ListView(
        controller: scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: widget.padding,
        children: widget.children,
      ),
      ListenableBuilder(
        listenable: scroll,
        builder: (_, _) => _ToTop(
          visible: scroll.hasClients && scroll.offset > 160,
          zh: widget.zh,
          dock: widget.dock,
          onTap: top,
        ),
      ),
    ],
  );
}

Rect? _origin(BuildContext? source) {
  final box = source?.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

// Release with the current velocity. A quick tap still imparts a small impulse,
// even when both pointer events arrive before the first animation frame.
class _WindowPress extends StatefulWidget {
  const _WindowPress({super.key, required this.child, this.scale = .94});
  final Widget child;
  final double scale;
  @override
  State<_WindowPress> createState() => _WindowPressState();
}

class _WindowPressState extends State<_WindowPress>
    with SingleTickerProviderStateMixin {
  late final force = AnimationController.unbounded(vsync: this);
  Offset? start;
  void press(PointerDownEvent e) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    start = e.position;
    force.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 1350, damping: 64),
        force.value,
        1,
        force.velocity,
      ),
    );
  }

  void release({bool cancelled = false}) {
    if (start == null) return;
    start = null;
    final speed = cancelled
        ? 0.0
        : math.max(force.velocity, 38 * (1 - force.value));
    force.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 640, damping: 32),
        force.value,
        0,
        speed,
      ),
    );
  }

  @override
  void dispose() {
    force.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: press,
    onPointerMove: (e) {
      if (start != null && (start! - e.position).distance > 9)
        release(cancelled: true);
    },
    onPointerUp: (_) => release(),
    onPointerCancel: (_) => release(cancelled: true),
    child: AnimatedBuilder(
      animation: force,
      child: widget.child,
      builder: (_, child) => Transform.scale(
        scale: 1 - (1 - widget.scale) * force.value,
        transformHitTests: false,
        child: child,
      ),
    ),
  );
}

// The paper grows out of the tapped control. The cover moves independently in
// the Navigator's Hero overlay, so its path isn't clipped by the growing page.
Future<T?> _windowPush<T>(
  BuildContext context,
  Widget page, {
  Rect? from,
}) async {
  final viewport = MediaQuery.sizeOf(context);
  final width = math.min(460.0, viewport.width);
  final panel = Rect.fromCenter(
    center: viewport.center(Offset.zero),
    width: width,
    height: viewport.height,
  );
  final start =
      from ??
      Rect.fromCenter(
        center: Offset(
          panel.center.dx,
          panel.height * (page is _Reading ? .65 : .92),
        ),
        width: page is _Reading ? 96 : 110,
        height: page is _Reading ? 96 : 44,
      );
  final (enter, exit) = switch (page) {
    _WindowHome() => (385, 275),
    _Reading() => (395, 305),
    _JournalEditor() => (345, 245),
    _ => (300, 220),
  };
  final reduced = MediaQuery.disableAnimationsOf(context);
  CurvedAnimation? surface;
  final route = PageRouteBuilder<T>(
    transitionDuration: motion(context, enter),
    reverseTransitionDuration: motion(context, exit),
    pageBuilder: (_, _, _) => RepaintBoundary(child: page),
    transitionsBuilder: (_, animation, _, child) {
      if (reduced) return child;
      surface ??= CurvedAnimation(
        parent: animation,
        curve: page is _Reading
            ? const Cubic(.26, .72, .22, 1)
            : const Cubic(.18, .81, .23, 1),
        reverseCurve: const Cubic(.48, .01, .75, .55),
      );
      final t = surface!.value;
      final distance = 1 - t;
      final anchor = Alignment(
        (start.center.dx - panel.center.dx) / (width / 2),
        (start.center.dy - panel.center.dy) / (panel.height / 2),
      );
      return Stack(
        fit: StackFit.expand,
        children: [
          if (t < 1)
            Positioned.fromRect(
              rect: panel,
              child: ColoredBox(color: Colors.black.withValues(alpha: .08 * t)),
            ),
          ClipPath(
            key: const ValueKey('window-paper'),
            clipBehavior: t == 1 ? Clip.none : Clip.antiAlias,
            clipper: _WindowClip(
              start,
              panel,
              t,
              round: page is _WindowHome && page.articleId == null,
            ),
            child: ColoredBox(
              color: _paperWhite,
              child: Transform.scale(
                scale: 1 - (page is _Reading ? .055 : .11) * distance,
                alignment: anchor,
                child: Opacity(
                  opacity: ((t - .13) / .72).clamp(0.0, 1.0),
                  child: child,
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
  final response = await Navigator.of(context).push<T>(route);
  await route.completed;
  surface?.dispose();
  return response;
}

class _WindowClip extends CustomClipper<Path> {
  const _WindowClip(this.start, this.panel, this.t, {required this.round});
  final Rect start, panel;
  final double t;
  final bool round;
  @override
  Path getClip(Size size) {
    final r = Rect.lerp(start, panel, t)!;
    final corner = round
        ? r.shortestSide * .5 * (1 - t * t)
        : math.min(27.0, r.shortestSide / 2) * (1 - t * t * t);
    return Path()
      ..addRRect(RRect.fromRectAndRadius(r, Radius.circular(corner)));
  }

  @override
  bool shouldReclip(_WindowClip old) =>
      old.t != t || old.start != start || old.panel != panel;
}

// Content and underline share one position. Tapping sets a destination;
// a drag can take over the current motion without first jumping to a tab.
class _WindowPanes extends StatefulWidget {
  final int initial;
  const _WindowPanes({
    super.key,
    this.initial = 0,
    required this.labels,
    this.giftHint,
    this.inline = false,
    required this.children,
  });
  final List<String> labels;
  final String? giftHint;
  final bool inline;
  final List<Widget> children;
  @override
  State<_WindowPanes> createState() => _WindowPanesState();
}

class _WindowPanesState extends State<_WindowPanes>
    with SingleTickerProviderStateMixin {
  late final position = AnimationController.unbounded(
    vsync: this,
    value: widget.initial.toDouble(),
  );
  late final visited = <int>{widget.initial};
  late int index = widget.initial;
  int? draggingFrom;
  double raw = 0;
  int get last => widget.children.length - 1;

  @override
  void dispose() {
    position.dispose();
    super.dispose();
  }

  void select(int to, {double? velocity}) {
    draggingFrom = null;
    if (index != to) {
      FocusScope.of(context).unfocus();
      setState(() => index = to);
    }
    final delta = (to - position.value).abs();
    if (MediaQuery.disableAnimationsOf(context) || delta < .0001) {
      position.value = to.toDouble();
    } else if (velocity != null) {
      position.animateWith(
        SpringSimulation(
          const SpringDescription(mass: 1, stiffness: 470, damping: 40),
          position.value,
          to.toDouble(),
          velocity,
          snapToEnd: true,
        ),
      );
    } else {
      position.animateTo(
        to.toDouble(),
        duration: Duration(milliseconds: (192 + 106 * delta).round()),
        curve: const Cubic(.24, .78, .26, 1),
      );
    }
  }

  void start(DragStartDetails details) {
    position.stop();
    final x = position.value;
    draggingFrom = x.round().clamp(0, last);
    final edge = x.clamp(0.0, last.toDouble());
    raw = edge + (x - edge) / .19;
  }

  void move(DragUpdateDetails details) {
    if (draggingFrom == null) return;
    raw -= details.delta.dx / context.size!.width;
    final edge = raw.clamp(0.0, last.toDouble());
    position.value = edge + .19 * (raw - edge);
  }

  void finish(double velocity, {bool cancel = false}) {
    final from = draggingFrom;
    if (from == null) return;
    final v = (-velocity / context.size!.width).clamp(-5.0, 5.0);
    final d = position.value - from;
    final step = cancel
        ? 0
        : v.abs() > 1.1
        ? v.sign.toInt()
        : d.abs() > .32
        ? d.sign.toInt()
        : 0;
    final to = (from + step).clamp(0, last);
    final outside = position.value < 0 || position.value > last;
    select(to, velocity: outside ? v * .19 : v);
  }

  Widget tab(int i, double x) {
    final weight = (1 - (i - x).abs()).clamp(0.0, 1.0);
    return Expanded(
      child: Semantics(
        button: true,
        selected: index == i,
        label: i == last ? widget.giftHint : null,
        child: _WindowPress(
          child: InkWell(
            onTap: () => select(i),
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            child: Center(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      widget.labels[i],
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.25,
                        color: Color.lerp(_faint, ink, weight),
                        fontWeight: FontWeight.lerp(
                          FontWeight.w400,
                          FontWeight.w700,
                          weight,
                        ),
                      ),
                    ),
                  ),
                  if (i == last && widget.giftHint != null)
                    const Positioned(
                      right: -8,
                      top: 0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: ink,
                        ),
                        child: SizedBox.square(dimension: 5),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    dragStartBehavior: DragStartBehavior.down,
    onHorizontalDragStart: start,
    onHorizontalDragUpdate: move,
    onHorizontalDragEnd: (d) => finish(d.velocity.pixelsPerSecond.dx),
    onHorizontalDragCancel: () => finish(0, cancel: true),
    child: AnimatedBuilder(
      animation: position,
      builder: (_, _) {
        final x = position.value;
        Widget pane(int i) {
          final visible = (i - x).abs() < 1;
          if (visible) visited.add(i);
          if (!visited.contains(i) || (widget.inline && !visible))
            return const SizedBox.shrink();
          return Offstage(
            key: ValueKey(i),
            offstage: !visible,
            child: TickerMode(
              enabled: visible,
              child: IgnorePointer(
                ignoring: i != index || (i - x).abs() > .05,
                child: FractionalTranslation(
                  translation: Offset(i - x, 0),
                  child: RepaintBoundary(child: widget.children[i]),
                ),
              ),
            ),
          );
        }

        final body = ClipRect(
          child: Stack(
            fit: widget.inline ? StackFit.passthrough : StackFit.expand,
            children: [for (int i = 0; i <= last; i++) pane(i)],
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: widget.inline ? Colors.white : _paperWhite,
              child: SizedBox(
                height: 49,
                child: LayoutBuilder(
                  builder: (context, size) {
                    final cell = size.maxWidth / widget.labels.length;
                    final center = (x.clamp(0.0, last.toDouble()) + .5) * cell;
                    final width =
                        32 + 9 * math.sin(math.pi * (x - x.round()).abs());
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        const Align(
                          alignment: Alignment.bottomCenter,
                          child: Divider(height: 1, color: _rule),
                        ),
                        Positioned(
                          left: center - width / 2,
                          bottom: 0,
                          width: width,
                          height: 3,
                          child: const DecoratedBox(
                            decoration: BoxDecoration(
                              color: ink,
                              borderRadius: BorderRadius.all(
                                Radius.circular(2),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [for (int i = 0; i <= last; i++) tab(i, x)],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            if (widget.inline)
              AnimatedSize(
                alignment: Alignment.topCenter,
                duration: motion(context, 190),
                curve: glide,
                child: body,
              )
            else
              Expanded(child: body),
          ],
        );
      },
    ),
  );
}
