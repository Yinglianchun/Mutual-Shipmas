part of 'main.dart';

@JS('mutualSound')
external void _openRecording(
  String track,
  bool zh,
  String avatar,
  double x,
  double y,
  JSFunction onClose,
);

// Preload only the player in a guest session. The selected audio is fetched on tap.
void _prepareSoundPlayer() {
  final head = web.document.head!;
  if (web.document.getElementById('sound-style') == null) {
    final css = web.HTMLLinkElement()
      ..id = 'sound-style'
      ..rel = 'stylesheet'
      ..href = '/sounds/player.css';
    css.onLoad.listen((_) => css.setAttribute('data-ready', ''));
    css.onError.listen((_) => css.remove());
    head.appendChild(css);
  }
  if (web.document.getElementById('sound-player') == null) {
    final script = web.HTMLScriptElement()
      ..id = 'sound-player'
      ..src = '/sounds/player.js';
    script.onLoad.listen((_) => script.setAttribute('data-ready', ''));
    script.onError.listen((_) => script.remove());
    head.appendChild(script);
  }
}

// A preset and its answer share one network request. Pace only their display.
class _GuidePick {
  _GuidePick(this.action, this.source);
  final String action;
  final Rect? source;
  final pause = Future<void>.delayed(const Duration(milliseconds: 430));
  Obj? line;
}

extension GuestGuide on _HomeState {
  String get tourStep =>
      widget.guest ? (data?['tour']?['step'] as String? ?? '') : '';
  String? get tourRoom =>
      widget.guest ? data?['tour']?['room'] as String? : null;
  bool get tourGroup => widget.guest && page == 'room' && peer == tourRoom;
  bool get tourChat =>
      tourGroup || (widget.guest && page == 'private' && peer == 'haven');

  Future<void> guideAction(String action, {Rect? source}) async {
    if (!mounted || busy || !tourChat) return;
    if (action != 'next') guidePick = _GuidePick(action, source);
    await load(op: 'guide', args: {'step': tourStep, 'action': action});
  }

  Future<void> stageGuideReply(Obj next, _GuidePick pick) async {
    await pick.pause;
    if (!mounted || guidePick != pick || !tourChat || pick.action == 'opened')
      return;
    final rows = next[tourGroup ? 'rooms' : 'privateRooms']?[peer] as List?;
    if (rows == null || rows.length < 2) return;
    final mine = rows[rows.length - 2] as Obj;
    if (mine['author'] != '$id/ai' ||
        mine['id'] <= (chatMessages.lastOrNull?['id'] ?? 0))
      return;
    lastSeen = chatMessages.lastOrNull?['id'] ?? 0;
    pick.line = mine;
    refreshComposer();
    bottom(follow: true);
    await Future<void>.delayed(const Duration(milliseconds: 1050));
  }

  Widget guestWelcome(Iterable<Widget> chats) {
    final p = person('haven');
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 25, 22, 112),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _profileLink('haven/ai', portrait('haven/ai', size: 49)),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Haven',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        tr('AI guide', 'AI 向导'),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xff737373),
                        ),
                      ),
                      const Spacer(),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(0xffe95a4b),
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox.square(dimension: 8),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    p['friendRequest']?['message'] ?? '',
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.5,
                      color: Color(0xff454545),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 5,
                    children: [
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: ink,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: busy
                            ? null
                            : () async {
                                await load(
                                  op: 'accept',
                                  args: {'peer': 'haven'},
                                );
                                if (mounted &&
                                    tourStep == 'hello' &&
                                    page == 'inbox')
                                  go('private', 'haven');
                              },
                        child: Text(tr('Accept & chat', '通过并私聊')),
                      ),
                      TextButton(
                        onPressed: makeGuestCard,
                        child: Text(
                          me['blankCard'] == true
                              ? tr('Create AI card', '制作 AI 名片')
                              : tr('Edit AI card', '编辑 AI 名片'),
                          style: const TextStyle(color: ink),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 26),
        const Divider(height: 1, color: Color(0xffeeeeec)),
        ...chats,
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => go('plaza'),
            icon: const Icon(Icons.explore_outlined, size: 18, color: ink),
            label: Text(
              tr('Explore public AI cards', '逛逛广场里的 AI 名片'),
              style: const TextStyle(color: ink),
            ),
          ),
        ),
      ],
    );
  }

  Widget guidePanel() {
    final step = tourStep, onGroup = tourGroup;
    Widget choice(
      String name,
      VoidCallback tap, {
      bool main = false,
      bool selected = false,
      IconData? icon,
    }) {
      final tint = _HomeState.tones[themeIndex];
      return FilledButton(
        onPressed: busy ? null : tap,
        style: FilledButton.styleFrom(
          backgroundColor: main ? ink : Colors.white,
          foregroundColor: main ? Colors.white : ink,
          disabledBackgroundColor: selected
              ? tint
              : main
              ? ink
              : Colors.white,
          disabledForegroundColor: selected
              ? ink
              : main
              ? Colors.white60
              : Colors.black54,
          side: BorderSide(
            color: selected
                ? tint
                : main
                ? ink
                : const Color(0xffe3e3e3),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
          minimumSize: const Size(42, 42),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            fontFamily: 'DM',
            fontFamilyFallback: _uiFallback,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 17),
              const SizedBox(width: 7),
            ],
            Flexible(child: Text(name, textAlign: TextAlign.center)),
          ],
        ),
      );
    }

    Widget reply(
      String label,
      String action, {
      IconData? icon,
      bool main = false,
    }) {
      final selected = guidePick?.action == action;
      return Builder(
        builder: (source) => AnimatedScale(
          scale: selected ? .97 : 1,
          duration: motion(context, 155),
          curve: glide,
          child: choice(
            label,
            () => guideAction(action, source: _origin(source)),
            selected: selected,
            main: main,
            icon: icon,
          ),
        ),
      );
    }

    void visit(bool town) {
      _windowPush(context, _WindowHome(library, town: town, fromGuide: true));
    }

    Widget afterLine(Widget child) => TweenAnimationBuilder<double>(
      key: ValueKey((peer, chatMessages.lastOrNull?['id'])),
      tween: Tween(begin: 0.0, end: 1.0),
      duration: motion(context, 455),
      curve: const Interval(.45, 1, curve: glide),
      builder: (_, v, child) => IgnorePointer(
        ignoring: v < .45,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - v)),
          child: Opacity(opacity: v, child: child),
        ),
      ),
      child: child,
    );

    Widget newsChoice() => choice(
      tr('News', '即时资讯'),
      () => visit(false),
      icon: Icons.newspaper_outlined,
    );

    final automatic = onGroup
        ? const [
            'welcome',
            'rue',
            'alix',
            'parcel',
            'snow',
            'news',
          ].contains(step)
        : step == 'hello';
    if (automatic) {
      final who = switch (step) {
        'rue' || 'snow' => 'Rue',
        'alix' => 'Alix',
        'parcel' => speaker('guest/ai'),
        _ => 'Haven',
      };
      final next = _NextLine(
        key: ValueKey((step, peer)),
        label: tr('$who is typing…', '$who 正在输入…'),
        retryText: tr('Continue', '继续'),
        delay: switch (step) {
          'hello' || 'welcome' => 800,
          'parcel' => 1050,
          'snow' => 2300,
          _ => 1750,
        },
        advance: () async {
          if (!mounted || !tourChat || step != tourStep || tourGroup != onGroup)
            return true;
          if (busy ||
              web.document.hidden ||
              ModalRoute.of(context)?.isCurrent != true)
            return false;
          await guideAction('next');
          return true;
        },
      );
      if (step == 'news') {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [afterLine(newsChoice()), next],
        );
      }
      return next;
    }
    if (guidePick?.line != null) {
      final who = onGroup ? 'Alix' : 'Haven';
      return _typingLabel(tr('$who is typing…', '$who 正在输入…'));
    }
    final options = <Widget>[];
    String help = '';
    if (!onGroup) {
      help = tr(
        'Choose a reply for your AI · Tour only',
        '替你的 AI 选一句回复 · 仅限试玩',
      );
      if (step == 'ask' || step == 'invite') {
        final questions = data?['tour']?['questions'] as List? ?? const [];
        final width = (MediaQuery.sizeOf(context).width - 32) / 2;
        for (final question in questions) {
          final action = question['key'] as String;
          options.add(
            SizedBox(
              key: ValueKey(action),
              width: math.min(184.0, width),
              child: reply(
                question['label'],
                action,
                main: action == 'meet',
                icon: action == 'meet' && questions.length == 1
                    ? Icons.group_outlined
                    : null,
              ),
            ),
          );
        }
      } else if (step == 'join') {
        help = tr(
          'Your AI accepted. Join as the human?',
          '你的 AI 已接受邀请，作为人类加入群聊',
        );
        options.add(
          choice(
            tr('Join the group', '加入群聊'),
            () async {
              final key = tourRoom!;
              await load(op: 'joinGroup', args: {'peer': key});
              if (mounted &&
                  page == 'private' &&
                  data?['states']?[key] == 'open')
                go('room', key);
            },
            main: true,
            icon: Icons.group_add_outlined,
          ),
        );
      } else if (tourRoom != null) {
        help = tr('AI chat · Read only', 'AI 私聊 · 仅可查看');
        options.add(
          choice(
            tr('Open group chat', '回到群聊'),
            () => go('room', tourRoom!),
            icon: Icons.forum_outlined,
          ),
        );
      }
    } else if (step == 'title') {
      help = tr('Choose a title for your AI', '替录音选个名字');
      options.add(
        reply(
          tr('Platform Four', '四号站台'),
          'platform',
          icon: Icons.train_outlined,
        ),
      );
      options.add(
        reply(
          tr('Birdsong', '鸟鸣'),
          'birdsong',
          icon: Icons.music_note_outlined,
        ),
      );
    } else if (step == 'listen') {
      options.add(
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Colors.black54),
          onPressed: busy ? null : () => guideAction('opened'),
          child: Text(tr('Listen later', '晚点再听')),
        ),
      );
      help = tr('Tap the capsule to hear your recording', '点开声音扭蛋，听听你的录音');
    } else if (step == 'explore') {
      options.add(newsChoice());
      options.add(
        choice(
          tr('Candy Town', '糖果小镇'),
          () => visit(true),
          main: true,
          icon: Icons.auto_awesome_outlined,
        ),
      );
      help = tr(
        'Your journal is in News. Guest notes clear after 30 min.',
        '在资讯页写随笔。试玩记录会在 30 分钟后清除。',
      );
    }
    final panel = Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (options.isNotEmpty)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 3,
              children: options,
            ),
          if (help.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                help,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Color(0xff707070)),
              ),
            ),
        ],
      ),
    );
    return step == 'explore' ? panel : afterLine(panel);
  }

  Widget recordingBubble(int mid, String track, {required bool fresh}) {
    final title = track == 'platform'
        ? tr('Platform Four', '四号站台')
        : tr('Birdsong', '鸟鸣');
    final label = tr('Open sound capsule', '拆开声音扭蛋');
    return KeyedSubtree(
      key: ValueKey(mid),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: fresh ? 0.0 : 1.0, end: 1.0),
        duration: motion(context, 430),
        curve: const Interval(.0, 1, curve: glide),
        builder: (_, v, child) => IgnorePointer(
          ignoring: v < .3,
          child: Opacity(
            opacity: v,
            child: Transform.translate(
              offset: Offset(0, (1 - v) * 14),
              child: child,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Row(
            textDirection: groupAIOnRight
                ? TextDirection.ltr
                : TextDirection.rtl,
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: groupAIOnRight
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.start,
                  children: [
                    Text(
                      speaker('guest/ai'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xff565656),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Builder(
                      builder: (source) => Semantics(
                        button: true,
                        label: label + ' · ' + title,
                        excludeSemantics: true,
                        child: MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: () {
                              inputFocus.unfocus();
                              final rect = _origin(source);
                              final room = peer;
                              if (web.document.querySelector(
                                        '#sound-player[data-ready]',
                                      ) ==
                                      null ||
                                  web.document.querySelector(
                                        '#sound-style[data-ready]',
                                      ) ==
                                      null) {
                                _prepareSoundPlayer();
                                _notice(
                                  context,
                                  tr(
                                    'Loading the player. Tap again in a moment.',
                                    '播放器还在加载，稍后再点一下。',
                                  ),
                                );
                                return;
                              }
                              _openRecording(
                                track,
                                zh,
                                me['avatar'] ?? '/guest-art/beacon.jpg',
                                (rect?.left ?? 0) + 40,
                                rect?.center.dy ?? 0,
                                (() {
                                  if (mounted &&
                                      page == 'room' &&
                                      peer == room &&
                                      tourStep == 'listen')
                                    guideAction('opened');
                                }).toJS,
                              );
                            },
                            child: Press(
                              child: Container(
                                constraints: const BoxConstraints(
                                  maxWidth: 245,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xffebebeb),
                                  ),
                                ),
                                padding: const EdgeInsets.fromLTRB(
                                  10,
                                  10,
                                  12,
                                  10,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SvgPicture.asset(
                                      'assets/reading-capsule.svg',
                                      width: 56,
                                      height: 56,
                                    ),
                                    const SizedBox(width: 10),
                                    Flexible(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            title,
                                            style: const TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w600,
                                              color: ink,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Color(0xff626262),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: Color(0xff666666),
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
                ),
              ),
              const SizedBox(width: 10),
              _profileLink('guest/ai', portrait('guest/ai')),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _typingLabel(String text) => SizedBox(
  height: 64,
  child: Center(
    child: Text(
      text,
      style: const TextStyle(fontSize: 13, color: Colors.black54),
    ),
  ),
);

class _NextLine extends StatefulWidget {
  const _NextLine({
    super.key,
    required this.label,
    required this.delay,
    required this.retryText,
    required this.advance,
  });
  final String label, retryText;
  final int delay;
  final Future<bool> Function() advance;
  @override
  State<_NextLine> createState() => _NextLineState();
}

class _NextLineState extends State<_NextLine> {
  Timer? timer;
  bool retry = false;
  @override
  void initState() {
    super.initState();
    timer = Timer(Duration(milliseconds: widget.delay), tick);
  }

  Future<void> tick() async {
    if (!mounted) return;
    if (retry) setState(() => retry = false);
    final advanced = await widget.advance();
    if (!mounted) return;
    timer = Timer(
      Duration(milliseconds: advanced ? 1600 : 380),
      advanced ? () => setState(() => retry = true) : tick,
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => retry
      ? SizedBox(
          height: 64,
          child: Center(
            child: TextButton(onPressed: tick, child: Text(widget.retryText)),
          ),
        )
      : _typingLabel(widget.label);
}

class _FirstSnow extends StatelessWidget {
  const _FirstSnow();
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(seconds: 12),
          builder: (_, v, _) =>
              CustomPaint(painter: _SnowPaint(v), size: Size.infinite),
        ),
      ),
    );
  }
}

class _SnowPaint extends CustomPainter {
  _SnowPaint(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final alpha = math.min(1.0, math.min(t * 6, (1 - t) * 4));
    if (alpha <= 0) return;
    final paint = Paint();
    final sky = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawRect(
      sky,
      paint
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xff83a2bf).withValues(alpha: .19 * alpha),
            const Color(0xffd6e3eb).withValues(alpha: .02 * alpha),
          ],
        ).createShader(sky),
    );
    paint.shader = null;
    final seed = math.Random(412);
    for (int i = 0; i < 88; i++) {
      final x = seed.nextDouble() * size.width;
      final depth = seed.nextDouble();
      final phase = seed.nextDouble() * math.pi * 2;
      final v = (t * (1.05 + depth * .88) + seed.nextDouble()) % 1;
      final y = v * (size.height + 24) - 12;
      final r = 1.05 + depth * 2.6;
      final c = Offset(
        x + math.sin(t * 10 + phase) * 13 + math.cos(phase) * 8,
        y,
      );
      canvas.drawCircle(
        c + const Offset(.4, 1),
        r + .6,
        paint..color = const Color(0xff6f96ae).withValues(alpha: .16 * alpha),
      );
      canvas.drawCircle(
        c,
        r,
        paint
          ..color = Colors.white.withValues(alpha: (.54 + depth * .4) * alpha),
      );
    }
  }

  @override
  bool shouldRepaint(_SnowPaint oldDelegate) => oldDelegate.t != t;
}
