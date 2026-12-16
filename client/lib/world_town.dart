part of 'main.dart';

class _RandomWindow extends StatefulWidget {
  const _RandomWindow(this.lib, {required this.refresh});
  final _Library lib;
  final VoidCallback refresh;
  @override
  State<_RandomWindow> createState() => _RandomWindowState();
}

class _RandomWindowState extends State<_RandomWindow> {
  _Library get lib => widget.lib;
  String tr(String en, String cn) => lib.tr(en, cn);
  final globe = GlobalKey();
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
          pageBuilder: (_, _, _) => _TownScene(lib, y: y),
        ),
      );
      if (!mounted || result != true) return;
    }
    if (!mounted || working) return;
    setState(() => working = true);
    try {
      final c = await lib.call('capsule_draw');
      if (!mounted) return;
      widget.refresh();
      if (c == null) {
        _windowAlert(
          context,
          tr('No fresh stories yet. Try again later.', '暂时没有新资讯，晚点再来抽吧。'),
        );
        return;
      }
      await unwrap(c);
    } catch (_) {
      if (mounted)
        _windowAlert(
          context,
          tr('Could not draw a capsule. Try again.', '抽取失败，请重试。'),
        );
    } finally {
      if (mounted) setState(() => working = false);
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
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 460),
      backgroundColor: Colors.white,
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
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            clipBehavior: Clip.none,
            padding: const EdgeInsets.fromLTRB(26, 0, 26, 22),
            child: Column(
              children: [
                if (reduced)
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
                Text(
                  mine
                      ? tr('A little mystery', '一颗小惊喜')
                      : tr('From ${lib.name}', '来自 ${lib.name}'),
                  textAlign: TextAlign.center,
                  style: _book(lib.zh, 36),
                ),
                const SizedBox(height: 9),
                Text(
                  mine
                      ? tr(
                          'Open it yourself or send it unopened.',
                          '自己拆开，或把这份未知送给小机。',
                        )
                      : tr('A story is waiting inside.', '里面藏着一篇文章。'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _faint),
                ),
                const SizedBox(height: 23),
                SizedBox(
                  width: double.infinity,
                  child: _Pill(
                    tr('Open capsule', '拆开扭蛋'),
                    Icons.auto_awesome_outlined,
                    () => Navigator.pop(ctx, 'open'),
                  ),
                ),
                if (mine) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: _Pill(
                      tr('Give to ${lib.name}', '送给 ${lib.name}'),
                      Icons.card_giftcard_rounded,
                      () => Navigator.pop(ctx, 'gift'),
                      light: true,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(tr('Keep for later', '暂时收好')),
                ),
              ],
            ),
          ),
        );
      },
    );
    // The pop result arrives before the reverse animation finishes.
    await sheet?.completed;
    if (!mounted || result == null) return;
    try {
      final gift = result == 'gift';
      final a = await lib.call(gift ? 'capsule_gift' : 'capsule_open', {
        'id': capsule['id'],
      });
      if (!mounted) return;
      widget.refresh();
      if (gift) {
        _windowAlert(
          context,
          tr('A sealed capsule for ${lib.name}.', '已将这颗扭蛋送给 ${lib.name}。'),
        );
      } else {
        await _windowPush(context, _Reading(lib, a));
      }
    } catch (_) {
      if (mounted)
        _windowAlert(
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
            if (mounted)
              _windowAlert(context, tr('Could not refresh.', '刷新失败。'));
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
                      semanticsLabel: tr('Candy machine', '扭蛋机'),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 11),
            Text(
              tr('Candy Town', '糖果小镇'),
              style: TextStyle(
                fontFamily: lib.zh ? 'CardSong' : 'Cormorant',
                fontFamilyFallback: const ['NotoSC'],
                fontSize: lib.zh ? 34 : 46,
                fontStyle: lib.zh ? FontStyle.normal : FontStyle.italic,
                height: 1.11,
                letterSpacing: lib.zh ? 0 : -1.3,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              tr(
                'Turn the handle and see what\nthe world sends you.',
                '转动旋钮，看看世界\n今天寄来了什么。',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: _faint, height: 1.45, fontSize: 15),
            ),
            const SizedBox(height: 22),
            Center(
              child: _Pill(
                tr('Step inside', '走进小镇'),
                Icons.arrow_forward_rounded,
                () => draw(town: true),
              ),
            ),
            Center(
              child: _WindowPress(
                child: TextButton(
                  onPressed: () => draw(),
                  child: Text(
                    tr('Quick draw', '直接抽取'),
                    style: const TextStyle(color: _faint, fontSize: 13),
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
  const _TownArrival(this.progress, this.zh);
  final Animation<double> progress;
  final bool zh;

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
                  zh ? '走进糖果小镇' : 'Entering Candy Town',
                  style: TextStyle(
                    fontFamily: zh ? 'CardSong' : 'Cormorant',
                    fontSize: zh ? 23 : 28,
                    fontStyle: zh ? FontStyle.normal : FontStyle.italic,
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
  const _TownScene(this.lib, {required this.y});
  final _Library lib;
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
      Navigator.pop(context, draw);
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
    final tr = widget.lib.tr;
    final ms = motion(context, 670).inMilliseconds;
    if (failed)
      return _WindowFrame(
        tr('Candy Town', '糖果小镇'),
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _CandyBall(76),
              const SizedBox(height: 24),
              Text(tr('3D is unavailable here.', '当前设备暂时无法打开 3D 小镇。')),
              const SizedBox(height: 18),
              _Pill(
                tr('Quick draw', '直接抽取'),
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
                        Positioned.fill(
                          child: _TownArrival(progress, widget.lib.zh),
                        ),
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
                                    icon: const Icon(
                                      Icons.chevron_left_rounded,
                                      size: 26,
                                    ),
                                  ),
                                  const Spacer(),
                                  TextButton(
                                    onPressed: () => close(true),
                                    child: Text(tr('Quick draw', '直接抽取')),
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
                  f.title = tr('Candy Town', '糖果小镇');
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
                  f.src =
                      '/town/index.html?guided=1&lang=${widget.lib.zh ? 'zh' : 'en'}';
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
