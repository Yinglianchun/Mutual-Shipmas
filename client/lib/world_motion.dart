part of 'main.dart';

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

// A tap unfolds the next pane from its tab. A horizontal drag stays attached
// to the pointer and carries its release velocity into the nearest page.
class _WindowPanes extends StatefulWidget {
  const _WindowPanes({required this.controller, required this.children});
  final TabController controller;
  final List<Widget> children;
  @override
  State<_WindowPanes> createState() => _WindowPanesState();
}

class _WindowPanesState extends State<_WindowPanes>
    with SingleTickerProviderStateMixin {
  TabController get tabs => widget.controller;
  late final AnimationController spring =
      AnimationController.unbounded(vsync: this)..addListener(() {
        if (!tabs.indexIsChanging) tabs.offset = clampOffset(spring.value);
      });
  bool dragging = false;
  late int target;
  final visited = <int>{};
  double begin = 0;
  @override
  void initState() {
    super.initState();
    target = tabs.index;
    tabs.addListener(changed);
  }

  void changed() {
    if (target == tabs.index) return;
    target = tabs.index;
    if (tabs.indexIsChanging) {
      spring.stop();
      dragging = false;
      begin = tabs.animation!.value;
    }
    FocusScope.of(context).unfocus();
  }

  @override
  void dispose() {
    tabs.removeListener(changed);
    spring.dispose();
    super.dispose();
  }

  void start(DragStartDetails d) {
    if (tabs.indexIsChanging) return;
    spring.stop();
    dragging = true;
  }

  double clampOffset(double offset) => offset.clamp(
    tabs.index == 0 ? 0.0 : -1.0,
    tabs.index == tabs.length - 1 ? 0.0 : 1.0,
  );
  void move(DragUpdateDetails d) {
    if (!dragging) return;
    tabs.offset = clampOffset(tabs.offset - d.delta.dx / context.size!.width);
  }

  void finish(double velocity) {
    if (!dragging) return;
    dragging = false;
    final v = (-velocity / context.size!.width).clamp(-5.0, 5.0);
    final d = tabs.offset;
    final step = (d.abs() > .32 || (v.abs() > 1.1 && d * v > 0)) && d * v > -.28
        ? d.sign.toInt()
        : 0;
    if (MediaQuery.disableAnimationsOf(context)) {
      tabs.offset = 0;
      tabs.index += step;
      return;
    }
    spring
        .animateWith(
          SpringSimulation(
            const SpringDescription(mass: 1, stiffness: 490, damping: 42),
            d,
            step.toDouble(),
            v,
          ),
        )
        .then((_) {
          if (!mounted) return;
          if (step != 0) tabs.index += step;
          tabs.offset = 0;
        });
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragStart: start,
      onHorizontalDragUpdate: move,
      onHorizontalDragEnd: (d) => finish(d.velocity.pixelsPerSecond.dx),
      onHorizontalDragCancel: () => finish(0),
      child: AnimatedBuilder(
        animation: Listenable.merge([tabs, tabs.animation!]),
        builder: (_, _) {
          final active = tabs.index;
          final swapping = tabs.indexIsChanging && !reduced;
          final x = tabs.animation!.value;
          final delta = active - begin;
          final t = swapping && delta.abs() > .001
              ? ((x - begin) / delta).clamp(0.0, 1.0)
              : 1.0;
          // Changing the stacking order never recreates a list or its scroll state.
          Widget pane(int i) {
            final front = active == i;
            final show =
                front ||
                (swapping ? i == tabs.previousIndex : (i - x).abs() < 1);
            if (show) visited.add(i);
            if (!visited.contains(i)) return const SizedBox.shrink();
            final travel = tabs.indexIsChanging ? 0.0 : i - x;
            final lift = swapping && front ? 1 - t : 0.0;
            final scale = swapping && !front ? 1 - .024 * t : 1 - .021 * lift;
            return Offstage(
              key: ValueKey(i),
              offstage: !show,
              child: TickerMode(
                enabled: show,
                child: IgnorePointer(
                  ignoring: !front,
                  child: ClipPath(
                    clipBehavior: lift > 0 ? Clip.antiAlias : Clip.none,
                    clipper: _TabPaper(i, t),
                    child: FractionalTranslation(
                      translation: Offset(travel, 0),
                      child: ColoredBox(
                        color: _paperWhite,
                        child: Transform.translate(
                          offset: Offset(0, -11 * lift),
                          child: DecoratedBox(
                            position: DecorationPosition.foreground,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(
                                alpha: !front && swapping ? .095 * t : 0,
                              ),
                            ),
                            child: Transform.scale(
                              scale: scale,
                              alignment: Alignment.topCenter,
                              child: widget.children[i],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          return ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                for (int i = 0; i < tabs.length; i++)
                  if (i != active) pane(i),
                pane(active),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TabPaper extends CustomClipper<Path> {
  const _TabPaper(this.index, this.progress);
  final int index;
  final double progress;
  @override
  Path getClip(Size size) {
    final p = Curves.easeOut.transform(progress);
    final x = size.width * (index + .5) / 3;
    final w = Curves.easeOutCubic.transform(progress);
    final rect = Rect.fromLTRB(
      (x - 26) * (1 - w),
      0,
      size.width - (size.width - x - 26) * (1 - w),
      size.height * p,
    );
    return Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(28 * (1 - p))));
  }

  @override
  bool shouldReclip(_TabPaper old) =>
      old.index != index || old.progress != progress;
}
