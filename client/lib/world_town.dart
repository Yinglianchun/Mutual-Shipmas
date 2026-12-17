part of 'main.dart';

class _RandomWindow extends StatefulWidget {
  const _RandomWindow(this.lib, {required this.refresh, this.enter = false});
  final bool enter;
  final _Library lib;
  final VoidCallback refresh;
  @override
  State<_RandomWindow> createState() => _RandomWindowState();
}

class _RandomWindowState extends State<_RandomWindow> {
  _Library get lib => widget.lib;
  String tr(String en, String cn) => lib.tr(en, cn);
  final globe = GlobalKey();
  @override
  void initState() {
    super.initState();
    if (widget.enter)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            globe.currentContext != null &&
            ModalRoute.of(context)?.isCurrent == true)
          draw(town: true);
      });
  }

  bool working = false;
  Future<void> draw({bool town = false}) async {
    if (working) return;
    if (town) {
      final box = globe.currentContext!.findRenderObject()! as RenderBox;
      final y = box.localToGlobal(Offset(0, box.size.height * 90 / 251)).dy;
      final result = await Navigator.push<bool>(
        context,
        PageRouteBuilder(
          opaque: false,
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (_, _, _) => _TownScene(y: y),
        ),
      );
      if (!mounted) return;
      if (result != true) {
        if (widget.enter && ModalRoute.of(context)?.isCurrent == true) {
          Navigator.pop(context, result == false);
        }
        return;
      }
    }
    if (!mounted || working) return;
    setState(() => working = true);
    try {
      final c = await lib.call('capsule_draw');
      if (!mounted) return;
      widget.refresh();
      if (c == null) {
        _notice(
          context,
          tr('No fresh stories yet. Try again later.', '暂时没有新资讯，晚点再来抽吧。'),
        );
        return;
      }
      await unwrap(c);
    } catch (_) {
      if (mounted)
        _notice(
          context,
          tr('Could not draw a capsule. Try again.', '抽取失败，请重试。'),
        );
    } finally {
      if (mounted) {
        setState(() => working = false);
        if (town && widget.enter && ModalRoute.of(context)?.isCurrent == true) {
          Navigator.pop(context, true);
        }
      }
    }
  }

  Object? flyingId;
  Future<void> unwrap(Obj capsule, {Rect? source}) async {
    if (source != null && working) return;
    setState(() {
      working = true;
      flyingId = source == null ? null : capsule['id'];
    });
    try {
      await _showCapsule(capsule, source);
    } finally {
      if (mounted)
        setState(() {
          working = false;
          flyingId = null;
        });
    }
  }

  Future<void> _showCapsule(Obj capsule, Rect? source) async {
    ModalRoute<dynamic>? sheet;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final mine = capsule['from'] == '${lib.id}/human';
    bool sending = false, sent = false;
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 460),
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      showDragHandle: true,
      clipBehavior: Clip.none,
      sheetAnimationStyle: reduced
          ? AnimationStyle.noAnimation
          : AnimationStyle(
              duration: Duration(milliseconds: source == null ? 480 : 420),
              reverseDuration: const Duration(milliseconds: 300),
            ),
      builder: (ctx) {
        sheet = ModalRoute.of(ctx)!;
        final progress = sheet!.animation!;
        return StatefulBuilder(
          builder: (panel, update) {
            Future<void> deliver() async {
              if (sending || sent) return;
              update(() => sending = true);
              try {
                await Future.wait<void>([
                  lib.call('capsule_gift', {'id': capsule['id']}),
                  Future<void>.delayed(motion(panel, 520)),
                ]);
              } catch (_) {
                if (mounted)
                  _notice(
                    context,
                    tr(
                      'Could not confirm delivery. Pull to refresh.',
                      '寄送未确认，请下拉刷新。',
                    ),
                  );
                if (panel.mounted && sheet!.isCurrent) Navigator.pop(panel);
                return;
              }
              if (!mounted) return;
              widget.refresh();
              if (!panel.mounted || !sheet!.isCurrent) {
                _notice(
                  context,
                  tr('Sent to ${lib.name}', '已寄给 ${lib.name}'),
                  success: true,
                );
                return;
              }
              update(() => sent = true);
              await Future<void>.delayed(const Duration(milliseconds: 2550));
              if (panel.mounted && sheet!.isCurrent) Navigator.pop(panel);
            }

            return SafeArea(
              top: false,
              child: SingleChildScrollView(
                clipBehavior: Clip.none,
                padding: const EdgeInsets.fromLTRB(26, 0, 26, 22),
                child: AnimatedSize(
                  duration: motion(panel, 320),
                  curve: glide,
                  alignment: Alignment.topCenter,
                  child: _CapsuleDelivery(
                    sent: sent,
                    builder: (art, arrived) => Column(
                      children: [
                        if (art != null)
                          SizedBox(
                            height: _CapsuleDelivery.artSize,
                            child: FittedBox(child: art),
                          )
                        else if (reduced)
                          const _CandyBall(106)
                        else
                          SizedBox.square(
                            dimension: 106,
                            child: Builder(
                              builder: (anchor) => Flow(
                                clipBehavior: Clip.none,
                                delegate: _CapsuleFlight(
                                  progress,
                                  source,
                                  anchor,
                                  ctx,
                                  Overlay.of(ctx).context,
                                ),
                                children: const [_CandyBall(106)],
                              ),
                            ),
                          ),

                        const SizedBox(height: 20),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            arrived
                                ? tr('Sent to ${lib.name}', '已寄给 ${lib.name}')
                                : sent
                                ? tr('Sending…', '寄送中…')
                                : mine
                                ? tr('A little mystery', '一颗小惊喜')
                                : tr('From ${lib.name}', '来自 ${lib.name}'),
                            textAlign: TextAlign.center,
                            style: _book(lib.zh, sent ? 29 : 34),
                          ),
                        ),
                        const SizedBox(height: 9),
                        Opacity(
                          opacity: sent && !arrived ? 0 : 1,
                          child: Text(
                            sent
                                ? tr(
                                    'Sealed and ready to open.',
                                    '扭蛋还没拆，等对方亲手打开。',
                                  )
                                : mine
                                ? tr(
                                    'Open it yourself or send it unopened.',
                                    '自己拆开，或把这份未知送给 AI。',
                                  )
                                : tr('A story is waiting inside.', '里面藏着一篇文章。'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: _faint),
                          ),
                        ),
                        const SizedBox(height: 23),
                        if (sent)
                          SizedBox(
                            height: 52,
                            child: Center(
                              child: arrived
                                  ? _GiftDone(
                                      tr('Done', '完成'),
                                      () => Navigator.pop(ctx),
                                    )
                                  : null,
                            ),
                          )
                        else ...[
                          SizedBox(
                            width: double.infinity,
                            child: _Pill(
                              tr('Open capsule', '拆开扭蛋'),
                              Icons.auto_awesome_outlined,
                              sending ? null : () => Navigator.pop(ctx, 'open'),
                            ),
                          ),
                          if (mine) ...[
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: _Pill(
                                sending
                                    ? tr('Sending…', '寄送中…')
                                    : tr(
                                        'Give to ${lib.name}',
                                        '送给 ${lib.name}',
                                      ),
                                Icons.card_giftcard_rounded,
                                deliver,
                                light: true,
                                busy: sending,
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
                          TextButton(
                            onPressed: sending
                                ? null
                                : () => Navigator.pop(ctx),
                            child: Text(tr('Keep for later', '暂时收好')),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    if (result != 'open') await sheet?.completed;
    if (!mounted || result == null) return;
    try {
      final a = await lib.call('capsule_open', {'id': capsule['id']});
      if (!mounted) return;
      // Start decoding while the sheet closes. The reader uses this same image key.
      if (_webStory(a)) {
        unawaited(
          precacheImage(
            NetworkImage(_storyPhotoUrl(lib, a['id'])),
            context,
            onError: (_, _) {},
          ),
        );
      }
      await sheet?.completed;
      if (!mounted) return;
      widget.refresh();
      await _windowPush(context, _Reading(lib, a));
    } catch (_) {
      if (mounted)
        _notice(
          context,
          tr('Could not reach the capsule. Pull to refresh.', '扭蛋状态已变化，请下拉刷新。'),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = lib.entries('capsules');
    return LayoutBuilder(
      builder: (context, limits) => RefreshIndicator(
        onRefresh: () async {
          if (working) return;
          try {
            await lib.call('world');
            if (mounted) widget.refresh();
          } catch (_) {
            if (mounted) _notice(context, tr('Could not refresh.', '刷新失败。'));
          }
        },
        child: _NewsList(
          zh: lib.zh,
          padding: const EdgeInsets.fromLTRB(23, 0, 23, Dock.extent + 72),
          children: [
            SizedBox(height: math.max(13, limits.maxHeight * .048)),
            Center(
              child: _WindowPress(
                child: GestureDetector(
                  onTap: working ? null : () => draw(town: true),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: SvgPicture.asset(
                      'assets/candy-town.svg',
                      key: globe,
                      height: (limits.maxHeight * .41).clamp(167, 266),
                      semanticsLabel: 'Candy machine',
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 11),
            const Text(
              'Candy Town',
              style: TextStyle(
                fontFamily: 'Cormorant',
                fontSize: 46,
                fontStyle: FontStyle.italic,
                height: 1.11,
                letterSpacing: -1.3,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            const Text(
              'Turn the handle and see what\nthe world sends you.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _faint, height: 1.45, fontSize: 15),
            ),
            const SizedBox(height: 22),
            Center(
              child: _Pill(
                'Step inside',
                Icons.arrow_forward_rounded,
                () => draw(town: true),
              ),
            ),
            Center(
              child: _WindowPress(
                child: TextButton(
                  onPressed: () => draw(),
                  child: const Text(
                    'Quick draw',
                    style: TextStyle(color: _faint, fontSize: 13),
                  ),
                ),
              ),
            ),
            if (items.isNotEmpty) const Divider(height: 1, color: _rule),
            for (final c in items) _capsuleTile(c),
          ],
        ),
      ),
    );
  }

  Widget _capsuleTile(Obj c) {
    final ball = GlobalKey();
    return _WindowPress(
      key: ValueKey(c['id']),
      scale: .975,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 3),
        leading: Opacity(
          key: ball,
          opacity: flyingId != null && flyingId == c['id'] ? 0 : 1,
          child: const _CandyBall(36),
        ),
        title: Text(
          c['from'] == '${lib.id}/ai'
              ? tr('A gift from ${lib.name}', '${lib.name} 送来的扭蛋')
              : tr('Unopened capsule', '未拆开的扭蛋'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          _wDate(c['createdAt'], lib.zh),
          style: const TextStyle(fontSize: 12, color: _faint),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: working
            ? null
            : () {
                final box =
                    ball.currentContext!.findRenderObject()! as RenderBox;
                unwrap(
                  c,
                  source: Rect.fromPoints(
                    box.localToGlobal(Offset.zero),
                    box.localToGlobal(box.size.bottomRight(Offset.zero)),
                  ),
                );
              },
      ),
    );
  }
}

// Paint after layout to follow the sheet even when a drag reverses mid-flight.
class _CapsuleFlight extends FlowDelegate {
  _CapsuleFlight(
    this.progress,
    this.source,
    this.anchor,
    this.sheet,
    this.overlay,
  ) : super(repaint: progress);
  final Animation<double> progress;
  final Rect? source;
  final BuildContext anchor, sheet, overlay;

  @override
  void paintChildren(FlowPaintingContext context) {
    final t = progress.value;
    if (t == 1) {
      context.paintChild(0);
      return;
    }
    final box = anchor.findRenderObject()! as RenderBox;
    final center = context.size.center(Offset.zero);
    final panel = sheet.findRenderObject()! as RenderBox;
    final viewport = overlay.findRenderObject()! as RenderBox;
    final remaining =
        panel
            .localToGlobal(Offset(0, panel.size.height), ancestor: viewport)
            .dy -
        viewport.size.height;
    final origin = source;
    final Offset shift;
    final double scale, angle;
    if (origin != null) {
      final travel = Curves.easeOutCubic.transform(t);
      final arc = math.sin(math.pi * travel);
      shift =
          (box.globalToLocal(origin.center) - center) * (1 - travel) -
          Offset(0, remaining * travel + 48 * arc);
      final start = origin.width / context.size.width;
      scale = start + (1 - start) * travel + .064 * math.sin(math.pi * t);
      angle = .32 * math.sin(2 * math.pi * t) * (1 - t);
    } else {
      final fall = (t / .66).clamp(0.0, 1.0);
      final rebound = (t - .66).clamp(0.0, .34) / .34;
      final bounce = math.sin(math.pi * rebound) * (1 - rebound);
      shift = Offset(0, -remaining - 132 * (1 - fall * fall) - 18 * bounce);
      scale = .84 + .16 * fall + .04 * bounce;
      angle = -.46 * (1 - fall) + .11 * bounce;
    }
    context.paintChild(
      0,
      opacity: origin == null ? (t * 6).clamp(0.0, 1.0) : 1,
      transform: Matrix4.identity()
        ..translateByDouble(center.dx + shift.dx, center.dy + shift.dy, 0, 1)
        ..rotateZ(angle)
        ..scaleByDouble(scale, scale, 1, 1)
        ..translateByDouble(-center.dx, -center.dy, 0, 1),
    );
  }

  @override
  bool shouldRepaint(_CapsuleFlight oldDelegate) => true;
}

class _CandyBall extends StatelessWidget {
  const _CandyBall(this.size);
  final double size;
  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/reading-capsule.svg',
    width: size,
    height: size,
    excludeFromSemantics: true,
  );
}

// The grey capsule picks up the colours of the street as the scene warms up.
class _TownArrival extends StatelessWidget {
  const _TownArrival(this.progress);
  final Animation<double> progress;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: progress,
      child: const _CandyBall(96),
      builder: (_, ball) {
        final p = progress.value;
        final color = still
            ? 1.0
            : Curves.easeOut.transform((p * 2.2).clamp(0.0, 1.0));
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.lerp(
                  const Color(0xaafcfcfb),
                  const Color(0xbbfff5cf),
                  color,
                )!,
                Color.lerp(
                  const Color(0x99fcfcfb),
                  const Color(0x99ffd2d3),
                  color,
                )!,
                Color.lerp(
                  const Color(0xaafcfcfb),
                  const Color(0xaaceeeef),
                  color,
                )!,
              ],
            ),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.rotate(
                  angle: still ? 0 : math.sin(p * math.pi * 2) * .22,
                  child: ColorFiltered(
                    colorFilter: ColorFilter.matrix([
                      1 - .79 * color,
                      0,
                      0,
                      0,
                      201 * color,
                      0,
                      1 - .27 * color,
                      0,
                      0,
                      69 * color,
                      0,
                      0,
                      1 - .33 * color,
                      0,
                      84 * color,
                      0,
                      0,
                      0,
                      1,
                      0,
                    ]),
                    child: ball,
                  ),
                ),
                const SizedBox(height: 15),
                Text(
                  'Entering Candy Town',
                  style: TextStyle(
                    fontFamily: 'Cormorant',
                    fontSize: 28,
                    fontStyle: FontStyle.italic,
                    color: Color.lerp(ink, const Color(0xff753c42), color),
                  ),
                ),
                const SizedBox(height: 18),
                CustomPaint(
                  size: const Size(176, 12),
                  painter: _CandyProgress(p, color),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CandyProgress extends CustomPainter {
  const _CandyProgress(this.progress, this.color);
  final double progress, color;
  @override
  void paint(Canvas canvas, Size size) {
    final track = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(7),
    );
    final paint = Paint()..color = const Color(0xddffffff);
    canvas.drawRRect(track, paint);
    final width = (size.width - 4) * progress;
    final fill = RRect.fromLTRBR(2, 2, 2 + width, 10, const Radius.circular(5));
    canvas.save();
    canvas.clipRRect(fill);
    canvas.drawPaint(
      paint..color = Color.lerp(_pageInk, const Color(0xffdf6874), color)!,
    );
    paint
      ..color = const Color(0x99fff8dd)
      ..strokeWidth = 5;
    for (double x = width; x >= -10; x -= 13) {
      canvas.drawLine(Offset(x, 11), Offset(x + 7, 1), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CandyProgress old) =>
      old.progress != progress || old.color != color;
}

// Mount the 3D scene only while inside the town. The game never gets an actor,
// article, journal or session token. It can request exactly one sealed draw.
class _TownScene extends StatefulWidget {
  const _TownScene({required this.y});
  final double y;
  @override
  State<_TownScene> createState() => _TownSceneState();
}

class _TownSceneState extends State<_TownScene>
    with SingleTickerProviderStateMixin {
  web.HTMLIFrameElement? frame;
  late final JSFunction handler = onMessage.toJS;
  late final progress = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );
  late final Future<void> firstBeat;
  Timer? timeout;
  bool finished = false, ready = false, failed = false;
  @override
  void initState() {
    super.initState();
    web.window.addEventListener('message', handler);
    firstBeat = Future<void>.delayed(const Duration(milliseconds: 720));
    progress.animateTo(
      .88,
      duration: const Duration(seconds: 30),
      curve: const Cubic(.045, .55, .1, .93),
    );
    timeout = Timer(const Duration(seconds: 30), () => reveal(error: true));
  }

  Future<void> reveal({bool error = false}) async {
    if (!mounted || finished || ready || failed) return;
    timeout?.cancel();
    if (error) {
      progress.stop();
      setState(() => failed = true);
      return;
    }
    if (!MediaQuery.disableAnimationsOf(context)) await firstBeat;
    if (!mounted || finished || failed) return;
    await progress.animateTo(
      1,
      duration: motion(context, 290),
      curve: Curves.easeInQuad,
    );
    if (!mounted || finished || failed) return;
    frame?.style
      ?..pointerEvents = 'auto'
      ..setProperty('clip-path', 'circle(155% at 50% calc(50% - 45px))');
    await Future<void>.delayed(motion(context, 540));
    if (!mounted || finished || failed) return;
    setState(() => ready = true);
    frame?.contentWindow?.postMessage(
      'mutual-town:enter'.toJS,
      web.window.location.origin.toJS,
    );
  }

  Future<void> close(bool draw) async {
    if (!mounted || finished) return;
    finished = true;
    if (ready) {
      final duration = motion(context, 380);
      frame?.style
        ?..setProperty('transition-duration', '${duration.inMilliseconds}ms')
        ..setProperty('clip-path', 'circle(0px at 50% ${widget.y}px)');
      await Future<void>.delayed(duration);
    }
    if (mounted && ModalRoute.of(context)?.isCurrent == true)
      Navigator.pop(context, ready ? draw : null);
  }

  void onMessage(web.Event event) {
    final e = event as web.MessageEvent;
    if (frame == null ||
        e.origin != web.window.location.origin ||
        e.source != frame!.contentWindow ||
        finished ||
        !mounted)
      return;
    final message = e.data;
    if (message == null || !message.isA<JSString>()) return;
    switch ((message as JSString).toDart) {
      case 'mutual-town:ready':
        reveal();
      case 'mutual-town:draw':
        close(true);
      case 'mutual-town:back':
        close(false);
      case 'mutual-town:error':
        reveal(error: true);
    }
  }

  @override
  void dispose() {
    timeout?.cancel();
    progress.dispose();
    web.window.removeEventListener('message', handler);
    frame?.src = 'about:blank';
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ms = motion(context, 670).inMilliseconds;
    if (failed)
      return _WindowFrame(
        'Candy Town',
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _CandyBall(76),
              const SizedBox(height: 24),
              const Text('3D is unavailable here.'),
              const SizedBox(height: 18),
              _Pill(
                'Quick draw',
                Icons.auto_awesome_outlined,
                () => close(true),
              ),
            ],
          ),
        ),
      );
    return Center(
      child: SizedBox(
        width: 460,
        height: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (!ready)
              ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                  child: Material(
                    color: Colors.transparent,
                    child: Stack(
                      children: [
                        Positioned.fill(child: _TownArrival(progress)),
                        SafeArea(
                          child: ColoredBox(
                            color: Colors.transparent,
                            child: SizedBox(
                              height: 62,
                              child: Row(
                                children: [
                                  const SizedBox(width: 6),
                                  IconButton(
                                    onPressed: () => close(false),
                                    tooltip: 'Back',
                                    icon: const Icon(
                                      Icons.chevron_left_rounded,
                                      size: 26,
                                    ),
                                  ),
                                  const Spacer(),
                                  TextButton(
                                    onPressed: () => close(true),
                                    child: const Text('Quick draw'),
                                  ),
                                  const SizedBox(width: 9),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            // The hidden platform view must not intercept Back or Quick draw.
            IgnorePointer(
              ignoring: !ready,
              child: HtmlElementView.fromTagName(
                tagName: 'iframe',
                onElementCreated: (element) {
                  final f = element as web.HTMLIFrameElement;
                  frame = f;
                  f.title = 'Candy Town';
                  f.style
                    ..border = '0'
                    ..width = '100%'
                    ..height = '100%'
                    ..pointerEvents = 'none'
                    ..setProperty(
                      'clip-path',
                      'circle(0px at 50% calc(50% - 45px))',
                    )
                    ..setProperty(
                      'transition',
                      'clip-path ${ms}ms cubic-bezier(.46,0,.18,1)',
                    );
                  f.src = '/town/index.html?guided=1';
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GiftDone extends StatelessWidget {
  const _GiftDone(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: motion(context, 350),
    tween: Tween(begin: 0, end: 1),
    curve: const Interval(.20, 1, curve: glide),
    child: _Pill(label, Icons.check_rounded, onTap),
    builder: (_, v, child) => IgnorePointer(
      ignoring: v < .35,
      child: Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, 9 * (1 - v)),
          child: child,
        ),
      ),
    ),
  );
}

class _CapsuleDelivery extends StatelessWidget {
  static const artSize = 90.0;
  const _CapsuleDelivery({required this.sent, required this.builder});
  final bool sent;
  final Widget Function(Widget? art, bool arrived) builder;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: motion(context, 1507),
    tween: Tween(begin: 0, end: sent ? 1 : 0),
    child: !sent
        ? null
        : SizedBox.square(
            dimension: 94,
            // Only the glass should spin. Keep the shadow on the ground.
            child: ClipOval(
              child: OverflowBox(
                minWidth: 106,
                maxWidth: 106,
                minHeight: 106,
                maxHeight: 106,
                child: Transform.translate(
                  offset: const Offset(0, 2.65),
                  child: const _CandyBall(106),
                ),
              ),
            ),
          ),
    builder: (context, t, ball) {
      if (!sent) return builder(null, false);
      double phase(double a, double b) => ((t - a) / (b - a)).clamp(0, 1);
      // Roll in from just beyond the left edge, without crossing the centre.
      final width =
          math.min(MediaQuery.sizeOf(context).width, 460.0) * 106 / artSize;
      final roll = const Cubic(.26, .28, .44, 1).transform(phase(.13, .73));
      final x = -(width / 2 + 32) * (1 - roll);
      final settle = Curves.easeOut.transform(phase(.66, 1));
      Widget capsule(double dx, double dy, double radius, double angle) =>
          Transform.translate(
            offset: Offset(dx, dy),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Transform.translate(
                  offset: Offset(0, radius),
                  child: Transform.scale(
                    scaleY: .13,
                    child: Container(
                      width: radius * 2,
                      height: radius * 2,
                      decoration: const BoxDecoration(
                        gradient: RadialGradient(
                          colors: [Color(0x32000000), Color(0x00000000)],
                        ),
                      ),
                    ),
                  ),
                ),
                Transform.rotate(
                  angle: angle,
                  child: Transform.scale(scale: radius / 47, child: ball),
                ),
              ],
            ),
          );
      Widget waitingBall(int side) {
        // Both stay still until the incoming capsule passes in front of them.
        final start = side < 0 ? .48 : .57;
        final spread = Curves.easeInOut.transform(phase(start, start + .18));
        final bump = math.sin(math.pi * phase(start + .08, start + .34));
        final shift = 20 * spread + 7 * bump;
        return capsule(
          side * (32 + shift),
          -3 + 8 * spread - 3 * bump,
          25,
          side * (.10 + shift / 25),
        );
      }

      // At first contact the centres are one combined radius apart.
      const radii = 32.0 + 25;
      const verticalGap = 19.0 - (-3);
      final touching =
          x >= -32 - math.sqrt(radii * radii - verticalGap * verticalGap);
      final art = SizedBox(
        width: 268,
        height: 106,
        child: OverflowBox(
          minWidth: width,
          maxWidth: width,
          child: ClipRect(
            child: Stack(
              alignment: Alignment.center,
              children: [
                waitingBall(-1),
                waitingBall(1),
                capsule(
                  x,
                  19 - 5 * Curves.easeInOut.transform(phase(.49, .73)),
                  32,
                  x / 32,
                ),
                for (final side in [-1, 1])
                  Transform.translate(
                    offset: Offset(
                      side * (24 + 10 * settle),
                      -22 - 12 * settle,
                    ),
                    child: Transform.scale(
                      scale: math.sin(math.pi * phase(.66, .97)),
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        size: side < 0 ? 13 : 17,
                        color: ink,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      return builder(art, touching);
    },
  );
}
