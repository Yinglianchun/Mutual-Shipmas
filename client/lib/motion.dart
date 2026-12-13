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
  Map<String, String> get items => zh
      ? const {'plaza': '广场', 'feed': '朋友圈', 'me': '我的', 'inbox': '消息'}
      : const {
          'plaza': 'Plaza',
          'feed': 'Moments',
          'me': 'Me',
          'inbox': 'Inbox',
        };
  @override
  Widget build(BuildContext context) {
    final current = items.keys.toList().indexOf(active);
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
                for (final (i, key) in items.keys.indexed)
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
                      label: items[key],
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
                                  SvgPicture.asset('assets/tab$i.svg'),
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
                                              items[key]!,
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
