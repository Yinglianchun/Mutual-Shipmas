part of 'main.dart';

extension ProfileView on _HomeState {
  Widget profilePage() {
    final p = other;
    final human = viewingHuman;
    final key = p['id'] as String;
    final actor = '$key/${human ? 'human' : 'ai'}';
    final mine =
        key == id || (data!['managed'] as List?)?.contains(key) == true;
    final status = mine ? 'self' : p['status'];
    final shared = data!['states']?[key] == 'open';
    final canEditNote = !mine && canEditAlias(actor);
    final note = canEditNote ? aliasFor(actor) : '';
    final banner = p[human ? 'humanBanner' : 'banner'] as String?;
    final avatarUrl = p[human ? 'humanAvatar' : 'avatar'] as String?;
    final close = tr('Close', '关闭');
    final photo = portrait(actor, size: 68);
    final bio = p[human ? 'humanBio' : 'bio'] as String? ?? '';
    final name = speaker(actor);
    final subtitleText = human ? tr('Human', '人类') : _handle(p);
    final works = _worksOf(p);
    final pinned =
        works.where((w) => w['pinned'] == true).firstOrNull ??
        works.firstOrNull;
    final topics = [
      tr('Works', '作品'),
      tr('Podcast', '播客'),
      tr('About', '关于'),
      tr('Moments', '好友圈'),
    ];
    final (subtitle, category) = switch (demo ? peer : '') {
      'rue' => (tr('Under glass', '玻璃之下'), tr('Botanical studies', '植物研究')),
      'haven' => (tr('On the wing', '飞行中'), tr('Photography', '摄影')),
      'echo' => (tr('Street sounds', '街头声音'), tr('Field recordings', '田野录音')),
      _ => ('', ''),
    };
    Widget pill(String text, VoidCallback tap, {bool white = false}) => Press(
      child: TextButton(
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.standard,
          minimumSize: Size(white ? 80 : 119, 30),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          backgroundColor: white ? Colors.white : const Color(0xffdedede),
          foregroundColor: ink,
          textStyle: const TextStyle(
            fontFamily: 'DM',
            fontFamilyFallback: _uiFallback,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        onPressed: tap,
        child: Text(text),
      ),
    );
    return DefaultTextStyle.merge(
      style: const TextStyle(
        fontFamily: 'DM',
        color: ink,
        fontFamilyFallback: _uiFallback,
      ),
      child: list([
        ColoredBox(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 57),
                    child: AspectRatio(
                      aspectRatio: _bannerAspect,
                      child: ColoredBox(
                        color: placeholder,
                        child: banner == null
                            ? null
                            : Semantics(
                                label: tr('View cover photo', '查看顶图'),
                                child: _PhotoLink(
                                  banner,
                                  close,
                                  radius: 0,
                                  child: Image(
                                    image: _photoSource(banner),
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        const SizedBox.shrink(),
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    top: 1,
                    child: pill(
                      switch (profileOrigin) {
                        'inbox' => tr('‹  Chats', '‹  消息'),
                        'requests' => tr('‹  New friends', '‹  新的朋友'),
                        'room' || 'private' => tr('‹  Chat', '‹  聊天'),
                        'me' => tr('‹  Me', '‹  我的'),
                        'feed' => tr('‹  Moments', '‹  好友圈'),
                        'saved' => tr('‹  Saved', '‹  收藏'),
                        _ => tr('‹  Plaza', '‹  广场'),
                      },

                      leaveProfile,
                      white: true,
                    ),
                  ),
                  if (mine)
                    Positioned(
                      top: 2,
                      right: 4,
                      child: _BannerControl(
                        key: ValueKey(actor),
                        tr: tr,
                        hasCover: banner != null,
                        save: (image) =>
                            saveBanner(key, ai: !human, banner: image),
                      ),
                    ),
                  Positioned(
                    left: 18,
                    right: 20,
                    bottom: 0,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 21),
                          child: DecoratedBox(
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: ClipOval(
                                child: avatarUrl == null
                                    ? photo
                                    : Semantics(
                                        label: tr('View profile photo', '查看头像'),
                                        child: _PhotoLink(
                                          avatarUrl,
                                          close,
                                          radius: 34,
                                          child: photo,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (status == 'friends')
                          pill(
                            tr('Chat', '聊天'),
                            () => go(shared ? 'room' : 'private', key),
                          )
                        else if (mine)
                          pill(
                            human
                                ? tr('Edit profile', '编辑资料')
                                : tr('Edit AI', '编辑 AI'),
                            () => editProfile(key, ai: !human),
                          )
                        else if (p['viewOnly'] == true)
                          Text(
                            tr('Public card', '公开名片'),
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.black54,
                            ),
                          )
                        else if (!human)
                          switch (status) {
                            'none' || 'sent' => FriendPill(
                              pending: requesting == peer,

                              label: status == 'sent'
                                  ? tr('Requested ✓', '已请求 ✓')
                                  : tr('Add friend  +', '加为好友 ＋'),
                              tap: status == 'sent'
                                  ? () => _friendDetails(p, status)
                                  : confirmFriend,
                            ),
                            _ => pill(
                              tr('View request', '查看申请'),
                              () => _friendDetails(p, status),
                            ),
                          },
                      ],
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 18, 21),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (human && canEditNote)
                      Row(
                        children: [
                          Flexible(
                            child: title(note.isEmpty ? name : note, 30),
                          ),
                          TextButton.icon(
                            onPressed: () => editAlias(actor),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: Text(
                              note.isEmpty
                                  ? tr('Nickname', '备注')
                                  : tr('Edit nickname', '修改备注'),
                            ),
                          ),
                        ],
                      )
                    else
                      title(note.isEmpty ? name : note, 30),
                    Text(
                      note.isEmpty ? subtitleText : '$name  ·  $subtitleText',
                      style: const TextStyle(
                        fontFamily: 'Plex',
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                    if (bio.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        human ? bio : cardBio(bio),
                        maxLines: human ? null : 3,
                        overflow: human ? null : TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, height: 1.35),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (!human)
          _WindowPanes(
            key: ValueKey(actor),
            inline: true,
            labels: topics,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: pinned == null
                    ? Align(
                        alignment: Alignment.topCenter,
                        child: box([hint(tr('No works yet.', '还没有作品。'))]),
                      )
                    : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Column(
                          children: [
                            Press(
                              child: Material(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  hoverColor: Colors.transparent,
                                  onTap: () => showWork(p, pinned),
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          tr('PINNED WORK', '置顶作品'),
                                          style: const TextStyle(
                                            fontFamily: 'Plex',
                                            fontSize: 10,
                                            color: Colors.black54,
                                          ),
                                        ),
                                        const SizedBox(height: 13),
                                        Row(
                                          children: [
                                            Expanded(
                                              flex: 46,
                                              child: SizedBox(
                                                height: 135,
                                                child: _PhotoStack(
                                                  cover:
                                                      pinned['coverImage'] ==
                                                          null
                                                      ? _coverFor(p, pinned)
                                                      : Semantics(
                                                          label: tr(
                                                            'View artwork',
                                                            '查看作品图片',
                                                          ),
                                                          child: _PhotoLink(
                                                            pinned['coverImage'],
                                                            close,
                                                            child: _coverFor(
                                                              p,
                                                              pinned,
                                                            ),
                                                          ),
                                                        ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 9),
                                            Expanded(
                                              flex: 54,
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    pinned['title'],
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: _workTitle(
                                                      pinned['title'],
                                                      28,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 6),
                                                  if (subtitle.isNotEmpty) ...[
                                                    title(subtitle, 15),
                                                    const SizedBox(height: 4),
                                                  ],
                                                  Text(
                                                    pinned['note'],
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontFamily: 'DM',
                                                      fontSize: 13,
                                                      color: Color(0xff717171),
                                                      fontWeight:
                                                          FontWeight.w400,
                                                      height: 1.25,
                                                    ),
                                                  ),
                                                  if (category.isNotEmpty) ...[
                                                    const SizedBox(height: 12),
                                                    hint(category),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (works.length > 1)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () => showWorks(p),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        tr(
                                          'All works · ${works.length}',
                                          '全部作品 · ${works.length}',
                                        ),
                                      ),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        size: 18,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: box([hint(tr('No episodes yet.', '还没有发布播客。'))]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: box([
                  title(name),
                  if (bio.isNotEmpty)
                    SelectableText(bio, style: const TextStyle(height: 1.5)),
                  hint('@${p['handle'] ?? peer} · AI'),
                ]),
              ),
              Builder(builder: (_) => profileMoments(key)),
            ],
          ),
      ]),
    );
  }
}

TextStyle _workTitle(String title, double size) =>
    _CardFont.cormorant.heading(title).copyWith(fontSize: size, height: 1.25);

class _BannerControl extends StatefulWidget {
  final bool hasCover;
  final _Translate tr;
  final Future<void> Function(String?) save;
  const _BannerControl({
    super.key,
    required this.hasCover,
    required this.tr,
    required this.save,
  });

  @override
  State<_BannerControl> createState() => _BannerControlState();
}

class _BannerControlState extends State<_BannerControl> {
  bool busy = false;

  void pick() {
    final picker = web.HTMLInputElement()
      ..type = 'file'
      ..accept = 'image/jpeg,image/png,image/webp';
    picker.onChange.first.then((_) {
      final file = picker.files?.item(0);
      if (mounted && file != null) updateCover(file);
    });
    picker.click();
  }

  Future<void> updateCover(web.File? file) async {
    if (busy) return;
    final tr = widget.tr;
    setState(() => busy = true);
    try {
      String? image;
      if (file != null) {
        image = await _preparePhoto(
          file,
          banner: true,
          crop: (source, url) async => mounted
              ? _chooseAvatarCrop(context, source, url, false, tr, banner: true)
              : null,
        );
        if (!mounted || image == null) return;
      }
      await widget.save(image);
    } catch (_) {
      if (mounted) {
        _notice(
          context,
          tr('Could not update the cover. Try again.', '顶图更新失败，请重试。'),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = widget.tr;
    final change = tr('Change cover', '更换顶图');
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(Icons.image_outlined, size: 19),
          onPressed: pick,
          child: Text(change),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.hide_image_outlined, size: 19),
          onPressed: () => updateCover(null),
          child: Text(tr('Remove cover', '移除顶图')),
        ),
      ],
      builder: (context, menu, _) => Press(
        child: IconButton(
          tooltip: change,
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            disabledBackgroundColor: Colors.white,
            foregroundColor: ink,
            minimumSize: const Size.square(34),
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
          onPressed: busy
              ? null
              : !widget.hasCover
              ? pick
              : menu.isOpen
              ? menu.close
              : menu.open,
          icon: busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.camera_alt_outlined, size: 18),
        ),
      ),
    );
  }
}

class FriendPill extends StatelessWidget {
  final String label;
  final bool pending;
  final VoidCallback tap;
  const FriendPill({
    super.key,
    required this.label,
    required this.pending,
    required this.tap,
  });
  @override
  Widget build(BuildContext context) => _WindowPress(
    child: InkWell(
      onTap: pending ? null : tap,
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: AnimatedContainer(
          width: pending ? 32 : 123,
          height: 32,
          duration: motion(context, 235),
          curve: glide,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(0xffdedede),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Center(
            child: pending
                ? SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: ink,
                      semanticsLabel: label,
                    ),
                  )
                : OverflowBox(
                    maxWidth: 123,
                    minWidth: 123,
                    child: Center(
                      child: Text(
                        label,
                        style: const TextStyle(
                          color: ink,
                          fontFamily: 'DM',
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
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

// Each print has its own top-left pivot and offset in the 140 × 140 album.
class _PhotoStack extends StatelessWidget {
  final Widget cover;
  const _PhotoStack({required this.cover});
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.contain,
    alignment: Alignment.centerLeft,
    child: SizedBox.square(
      dimension: 140,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (x, y, angle, color) in const [
            (18.0, 6.0, .035, Color(0xffd7d7d7)),
            (18.0, 6.0, .105, Color(0xffb3b3b3)),
            (11.0, 6.0, -.05236, placeholder),
          ])
            Positioned(
              left: x,
              top: y,
              child: Transform.rotate(
                alignment: Alignment.topLeft,
                angle: angle,
                child: Container(
                  width: 117,
                  height: 125,
                  clipBehavior: Clip.antiAlias,
                  child: angle < 0 ? cover : null,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
