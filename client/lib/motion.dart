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

class Bubble extends StatelessWidget {
  const Bubble({
    super.key,
    required this.mine,
    required this.fresh,
    required this.child,
  });
  final bool mine, fresh;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final edge = mine ? Alignment.bottomRight : Alignment.bottomLeft;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: fresh ? 0.0 : 1.0, end: 1.0),
      duration: motion(context, 260),
      curve: glide,
      child: child,
      builder: (context, t, content) => Transform.translate(
        offset: Offset((mine ? 9 : -9) * (1 - t), 13 * (1 - t)),
        child: Transform.scale(
          alignment: edge,
          scale: .84 + .16 * t,
          child: Opacity(opacity: (t * 1.7).clamp(0.0, 1.0), child: content),
        ),
      ),
    );
  }
}

class Dock extends StatelessWidget {
  final String active;
  final ValueChanged<String> select;
  final bool zh;
  const Dock(this.active, this.select, this.zh, {super.key});
  static const tabs = ['plaza', 'feed', 'inbox', 'me'];
  static const icons = {'plaza': 0, 'feed': 1, 'inbox': 3, 'me': 2};
  List<String> get labels => zh
      ? const ['广场', '朋友圈', '消息', '我的']
      : const ['Plaza', 'Moments', 'Chats', 'Me'];
  @override
  Widget build(BuildContext context) {
    final current = tabs.indexOf(active);
    final duration = motion(context, 230);
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Container(
        width: 286,
        height: 52,
        padding: const EdgeInsets.all(6),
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
                  top: 0,
                  bottom: 0,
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
                    child: Semantics(
                      button: true,
                      selected: key == active,
                      label: labels[i],
                      child: Press(
                        scale: .88,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => select(key),
                          child: ClipRect(
                            child: OverflowBox(
                              minWidth: 0,
                              maxWidth: 125,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SvgPicture.asset(
                                    'assets/tab${icons[key]}.svg',
                                  ),
                                  AnimatedSize(
                                    duration: duration,
                                    curve: glide,
                                    alignment: Alignment.centerLeft,
                                    child: key == active
                                        ? Padding(
                                            padding: const EdgeInsets.only(
                                              left: 6,
                                            ),
                                            child: Text(
                                              labels[i],
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontFamily: 'DM',
                                                color: ink,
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
              ],
            );
          },
        ),
      ),
    );
  }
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
