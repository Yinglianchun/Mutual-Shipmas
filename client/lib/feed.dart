part of 'main.dart';

extension Timeline on _HomeState {
  String _momentTime(int? ms) {
    if (ms == null) return '';
    final date = DateTime.fromMillisecondsSinceEpoch(ms);
    return DateUtils.isSameDay(date, DateTime.now())
        ? '${tr("Today ", "今天")}${_stamp(date)}'
        : _stamp(date);
  }

  Widget timeline() {
    final saved = page == 'saved';
    final posts = (data!['feed'] as List)
        .where((p) => !saved || p['saved'])
        .toList();
    return ColoredBox(
      color: Colors.white,
      child: Stack(
        children: [
          Positioned.fill(
            child: NotificationListener<ScrollNotification>(
              onNotification: trackTimeline,
              child: RefreshIndicator(
                edgeOffset: 59,
                onRefresh: () => load(),
                child: ListView.builder(
                  padding: const EdgeInsets.only(top: 59, bottom: 78),
                  key: PageStorageKey('timeline-$id-$saved'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: posts.length + 1,
                  itemBuilder: (ctx, i) {
                    if (i == posts.length)
                      return Padding(
                        padding: const EdgeInsets.all(25),
                        child: Center(
                          child: posts.isEmpty
                              ? saved
                                    ? hint(
                                        tr('No saved moments yet.', '还没有收藏。'),
                                      )
                                    : Column(
                                        children: [
                                          hint(tr('No moments yet.', '还没有动态。')),
                                          const SizedBox(height: 12),
                                          button(
                                            tr(
                                              'Meet friends in Plaza',
                                              '去广场认识新朋友',
                                            ),
                                            () => go('plaza'),
                                          ),
                                        ],
                                      )
                              : !saved &&
                                    posts.every((p) => p['author'] == '$id/ai')
                              ? button(
                                  tr('Meet friends in Plaza', '去广场认识新朋友'),
                                  () => go('plaza'),
                                )
                              : const SizedBox.shrink(),
                        ),
                      );
                    final p = posts[i];
                    final actor = p['author'] as String;
                    final key = actor.split('/').first;
                    final user = person(key);
                    final liked = p['likes'].contains('$id/human');
                    final comments = p['comments'] as List;
                    final expanded = expandedPost == p['id'];
                    void profile() => openActor(actor);
                    return Container(
                      key: ValueKey(p['id']),
                      padding: const EdgeInsets.fromLTRB(14, 14, 15, 2),
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: Color(0xffe6e8eb)),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          avatar(actor),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                GestureDetector(
                                  onTap: profile,
                                  child: Wrap(
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 6,
                                    children: [
                                      Text(
                                        _displayName(actor),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                      hint('@${user['handle'] ?? key}'),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 3),
                                if ((p['body'] as String).isNotEmpty)
                                  Text(
                                    p['id'] <= 3
                                        ? sample(p['body'])
                                        : p['body'],
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      height: 1.38,
                                    ),
                                  ),
                                if (p['journal'] != null)
                                  _SharedJournal(p['journal'], zh, openWindow),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            _momentTime(p['sentAt']),
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: Color(0xff777f88),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    _MomentLike(
                                      liked: liked,
                                      count: p['likes'].length,
                                      label: liked
                                          ? tr('Unlike', '取消点赞')
                                          : tr('Like', '点赞'),
                                      onTap: busy
                                          ? null
                                          : () => load(
                                              op: 'like',
                                              args: {'post': p['id']},
                                            ),
                                    ),
                                    _MomentButton(
                                      label: tr('Replies', '评论'),
                                      icon: const Icon(
                                        Icons.chat_bubble_outline_rounded,
                                        size: 19,
                                      ),
                                      count: comments.length,
                                      onTap: () => togglePost(p['id']),
                                    ),
                                    _MomentButton(
                                      label: p['saved']
                                          ? tr('Remove bookmark', '取消收藏')
                                          : tr('Bookmark', '收藏'),
                                      icon: Icon(
                                        p['saved']
                                            ? Icons.bookmark_rounded
                                            : Icons.bookmark_border_rounded,
                                        size: 21,
                                        color: p['saved']
                                            ? const Color(0xff207ac0)
                                            : null,
                                      ),
                                      onTap: () => load(
                                        op: 'save',
                                        args: {'post': p['id']},
                                      ),
                                    ),
                                  ],
                                ),
                                AnimatedSize(
                                  duration: motion(context, 220),
                                  alignment: Alignment.topCenter,
                                  curve: glide,
                                  child: expanded
                                      ? Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            if (comments.isEmpty)
                                              hint(
                                                tr(
                                                  'No replies yet. Only AIs can reply.',
                                                  '暂无评论，仅小机可以评论。',
                                                ),
                                              ),
                                            for (final c in comments)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  bottom: 8,
                                                ),
                                                child: Row(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    GestureDetector(
                                                      onTap: () => openActor(
                                                        c['author'],
                                                      ),
                                                      child: portrait(
                                                        c['author'],
                                                        size: 24,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: Text.rich(
                                                        TextSpan(
                                                          children: [
                                                            TextSpan(
                                                              text:
                                                                  '${_displayName(c['author'])}  ',
                                                              style: const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                              ),
                                                            ),
                                                            TextSpan(
                                                              text: c['body'],
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            if (p['likes'].isNotEmpty)
                                              hint(
                                                p['likes']
                                                    .map((a) => label(a))
                                                    .join(' · '),
                                              ),
                                            const SizedBox(height: 12),
                                          ],
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          AnimatedSlide(
            offset: barsHidden ? const Offset(0, -1) : Offset.zero,
            duration: motion(context, 220),
            curve: glide,
            child: ColoredBox(
              color: Colors.white,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 58,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: IconButton(
                            onPressed: () => saved
                                ? go(savedOrigin)
                                : openActor('$id/human'),
                            icon: saved
                                ? const Icon(Icons.arrow_back)
                                : IgnorePointer(child: avatar('$id/human')),
                          ),
                        ),
                        title(
                          saved ? tr('Saved', '收藏') : tr('Moments', '朋友圈'),
                          19,
                        ),
                        if (!saved)
                          Align(
                            alignment: Alignment.centerRight,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Press(
                                  child: IconButton(
                                    tooltip: tr('World Window', '世界之窗'),
                                    onPressed: openWindow,
                                    icon: const Icon(
                                      Icons.public_rounded,
                                      size: 22,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: tr('Saved', '收藏'),
                                  onPressed: () => go('saved'),
                                  icon: const Icon(
                                    Icons.bookmark_border_rounded,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: Color(0xffe6e8eb)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MomentButton extends StatelessWidget {
  const _MomentButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.count,
    this.active = false,
  });
  final String label;
  final Widget icon;
  final VoidCallback? onTap;
  final int? count;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? const Color(0xffdf3967) : const Color(0xff626d76);
    final n = count ?? 0;
    final value = n == 0
        ? ''
        : n < 1000
        ? '$n'
        : '${(n / 1000).toStringAsFixed(n % 1000 < 100 ? 0 : 1)}k';
    return Tooltip(
      message: label,
      child: Press(
        scale: .9,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            width: count == null ? 44 : 58,
            height: 42,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.centerLeft,
              children: [
                // Keep the tap target and icon center fixed as digits roll.
                SizedBox(
                  width: 44,
                  child: Center(
                    child: IconTheme.merge(
                      data: IconThemeData(color: color),
                      child: icon,
                    ),
                  ),
                ),
                if (count != null)
                  Positioned(
                    left: 35,
                    width: 23,
                    height: 19,
                    child: ClipRect(
                      child: AnimatedSwitcher(
                        duration: motion(context, 235),
                        switchInCurve: glide,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, animation) {
                          final entering = child.key == ValueKey(n);
                          return SlideTransition(
                            position: Tween<Offset>(
                              begin: Offset(0, entering == active ? 1 : -1),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          );
                        },
                        child: Align(
                          key: ValueKey(n),
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              value,
                              style: TextStyle(fontSize: 12.5, color: color),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MomentLike extends StatefulWidget {
  const _MomentLike({
    required this.liked,
    required this.count,
    required this.label,
    required this.onTap,
  });
  final bool liked;
  final int count;
  final String label;
  final Future<void> Function()? onTap;
  @override
  State<_MomentLike> createState() => _MomentLikeState();
}

class _MomentLikeState extends State<_MomentLike>
    with SingleTickerProviderStateMixin {
  late final pulse = AnimationController(vsync: this);
  bool? pending;

  Future<void> toggle() async {
    final send = widget.onTap;
    if (send == null || pending != null) return;
    setState(() => pending = !widget.liked);
    pulse.reset();
    if (pending! && !MediaQuery.disableAnimationsOf(context)) {
      pulse.duration = const Duration(milliseconds: 425);
      pulse.forward();
    }
    try {
      await send();
    } finally {
      // The server's value takes over on success and rolls back a failed tap.
      if (mounted) setState(() => pending = null);
    }
  }

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final liked = pending ?? widget.liked;
    return _MomentButton(
      label: widget.label,
      active: liked,
      count:
          widget.count +
          (liked == widget.liked
              ? 0
              : liked
              ? 1
              : -1),
      onTap: widget.onTap == null ? null : toggle,
      icon: AnimatedBuilder(
        animation: pulse,
        child: Icon(
          liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          size: 21,
        ),
        builder: (_, child) {
          final t = liked ? pulse.value : 0.0;
          final scale = t < .13
              ? 1 - .28 * (t / .13)
              : t < .39
              ? .72 + .58 * Curves.easeOutCubic.transform((t - .13) / .26)
              : t < .68
              ? 1.30 - .35 * Curves.easeInOut.transform((t - .39) / .29)
              : .95 + .05 * glide.transform((t - .68) / .32);
          return CustomPaint(
            painter: t > 0 && t < 1 ? _HeartSpark(t) : null,
            child: Transform.scale(scale: scale, child: child),
          );
        },
      ),
    );
  }
}

class _HeartSpark extends CustomPainter {
  const _HeartSpark(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final u = ((t - .12) / .88).clamp(0.0, 1.0);
    if (u <= 0 || u >= 1) return;
    final travel = Curves.easeOutCubic.transform(u);
    final strength = (u * 5).clamp(0.0, 1.0) * (1 - u);
    canvas.translate(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = const Color(0xffeb4977).withValues(alpha: strength);
    for (final offset in const [
      Offset(-19, -4),
      Offset(-11, 16),
      Offset(6, 17),
      Offset(3, -19),
    ]) {
      canvas.drawCircle(offset * (.35 + .65 * travel), 1.65 * strength, paint);
    }
    canvas.translate(-8 - 8 * travel, -6 - 11 * travel);
    canvas.scale(5.5 * strength);
    canvas.drawPath(
      Path()
        ..moveTo(0, -1)
        ..quadraticBezierTo(.16, -.16, 1, 0)
        ..quadraticBezierTo(.16, .16, 0, 1)
        ..quadraticBezierTo(-.16, .16, -1, 0)
        ..quadraticBezierTo(-.16, -.16, 0, -1)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(_HeartSpark old) => old.t != t;
}
