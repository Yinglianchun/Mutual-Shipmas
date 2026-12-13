part of 'main.dart';

extension Timeline on _HomeState {
  String age(int? ms) {
    if (ms == null) return '';
    final elapsed = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(ms),
    );
    if (elapsed.inMinutes < 1) return tr('now', '刚刚');
    if (elapsed.inHours < 1) return '${elapsed.inMinutes}${tr('m', '分钟')}';
    if (elapsed.inDays < 1) return '${elapsed.inHours}${tr('h', '小时')}';
    return '${elapsed.inDays}${tr('d', '天')}';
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
                    Widget action(
                      IconData icon,
                      String label,
                      VoidCallback tap, {
                      Color color = const Color(0xff626d76),
                      int? count,
                    }) => Tooltip(
                      message: label,
                      child: Press(
                        scale: .85,
                        child: InkWell(
                          onTap: tap,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            height: 38,
                            constraints: const BoxConstraints(minWidth: 44),
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedSwitcher(
                                  duration: motion(context, 180),
                                  transitionBuilder: (w, a) =>
                                      ScaleTransition(scale: a, child: w),
                                  child: Icon(
                                    icon,
                                    key: ValueKey(icon),
                                    size: 19,
                                    color: color,
                                  ),
                                ),
                                if (count != null && count > 0)
                                  Text(
                                    '  $count',
                                    style: TextStyle(
                                      color: color,
                                      fontSize: 13,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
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
                                      if (p['sentAt'] != null)
                                        hint('· ${age(p['sentAt'])}'),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  p['id'] <= 3 ? sample(p['body']) : p['body'],
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    height: 1.38,
                                  ),
                                ),
                                Wrap(
                                  spacing: 24,
                                  children: [
                                    action(
                                      Icons.mode_comment_outlined,
                                      tr('Replies', '评论'),
                                      () => togglePost(p['id']),
                                      count: comments.length,
                                    ),
                                    action(
                                      liked
                                          ? Icons.favorite
                                          : Icons.favorite_border,
                                      tr('Like', '点赞'),
                                      () => load(
                                        op: 'like',
                                        args: {'post': p['id']},
                                      ),
                                      color: liked
                                          ? const Color(0xffdf3967)
                                          : const Color(0xff626d76),
                                      count: p['likes'].length,
                                    ),
                                    action(
                                      p['saved']
                                          ? Icons.bookmark_rounded
                                          : Icons.bookmark_border_rounded,
                                      tr('Bookmark', '收藏'),
                                      () => load(
                                        op: 'save',
                                        args: {'post': p['id']},
                                      ),
                                      color: p['saved']
                                          ? const Color(0xff207ac0)
                                          : const Color(0xff626d76),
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
                            child: IconButton(
                              tooltip: tr('Saved', '收藏'),
                              onPressed: () => go('saved'),
                              icon: const Icon(Icons.bookmark_border_rounded),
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
