part of 'main.dart';

const _topics = {
  'space': ('Space', '宇宙'),
  'nature': ('Nature', '自然'),
  'science': ('Science', '科学'),
  'arts': ('Arts', '艺术'),
  'history': ('History', '历史'),
};
const _faint = Color(0xff6c6c69), _rule = Color(0xffe8e8e6);
const _paperWhite = Color(0xfffcfcfb);
TextStyle _book(bool zh, double size) => TextStyle(
  fontFamily: zh ? 'CardSong' : 'Inria',
  fontFamilyFallback: zh ? const ['NotoSC'] : const ['CardSong', 'NotoSC'],
  fontStyle: FontStyle.normal,
  fontWeight: FontWeight.w400,
  fontSize: size * (zh ? .83 : .88),
  height: zh ? 1.08 : 1.2,
  letterSpacing: 0,
  color: ink,
);

// A feed can contain both Chinese and English regardless of the UI language.
TextStyle _storyHeading(String title, [double? size]) => _book(
  RegExp(r'[\u3400-\u9fff]').hasMatch(title),
  size ?? (title.length > 22 ? 31 : 37),
);

TextStyle _listTitle(String title, bool first, {bool seen = false}) {
  final color = seen ? _faint : ink;
  return first
      ? _storyHeading(title, 25).copyWith(height: 1.34, color: color)
      : TextStyle(
          fontSize: 16.5,
          fontWeight: FontWeight.w500,
          height: 1.36,
          color: color,
        );
}

const _type = TextStyle(
  fontFamily: 'Plex',
  fontFamilyFallback: ['NotoSC'],
  fontSize: 11,
  letterSpacing: .8,
  color: _faint,
);
String _wDate(int ms, bool zh) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return zh
      ? '${d.year}年${d.month}月${d.day}日'
      : '${d.day} ${months[d.month - 1]} ${d.year}';
}

String _local(Obj item, String key, bool zh) =>
    (zh ? item['${key}Zh'] : null) ?? item[key] ?? '';

class _Library {
  _Library(this.id, this.path, this.name, this.zh);
  final String id, path, name;
  final bool zh;
  String tr(String en, String cn) => zh ? cn : en;
  String topic(String id) {
    if (id.startsWith('q/')) return id.substring(2);
    if (id == 'web') return tr('Followed', '自选方向');
    final labels = _topics[id]!;
    return tr(labels.$1, labels.$2);
  }

  String text(Obj a, String k) => _local(a, k, zh);
  Obj? state;
  List<Obj> entries(String key) => (state![key] as List).cast<Obj>();
  List<Obj> get articles => entries('articles');
  List<String> get directions => (state!['directions'] as List).cast<String>();
  String channel(Obj a) {
    final topics = a['directions'] as List?;
    if (a['topic'] == 'web' && topics != null && topics.isNotEmpty)
      return topics.first;
    return topic(a['topic']);
  }

  String published(Obj a) {
    final millis = a['publishedAt'];
    if (millis is! int) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(millis);
    final now = DateTime.now();
    final age = now.difference(d);
    if (age.inMinutes < 1) return tr('Just now', '刚刚');
    if (age.inHours < 1)
      return tr('${age.inMinutes}m ago', '${age.inMinutes} 分钟前');
    if (age.inHours < 24)
      return tr('${age.inHours}h ago', '${age.inHours} 小时前');
    if (age.inDays < 7) return tr('${age.inDays}d ago', '${age.inDays} 天前');
    return _wDate(millis, zh);
  }

  String byline(Obj a) =>
      [a['source'], if (published(a).isNotEmpty) published(a)].join('  ·  ');
  List<Obj> get discoveries =>
      (state!['discoveries'] as List? ?? const []).cast<Obj>();
  Obj article(String id) => articles
      .followedBy(discoveries)
      .followedBy((state!['archive'] as List? ?? const []).cast<Obj>())
      .firstWhere((x) => x['id'] == id);
  Set<String> get interests =>
      (state!['interests'] as List).cast<String>().toSet();
  bool get hasGift => entries('capsules').any((c) => c['from'] == '$id/ai');
  Future<dynamic> call(String op, [Obj args = const {}]) async {
    final data = await accountPost(path, {
      'id': id,
      'op': op,
      'args': args,
      'lang': zh ? 'zh' : 'en',
    });
    state = data['world'];
    return data['result'];
  }
}

void _windowAlert(BuildContext context, String message) {
  final bar = ScaffoldMessenger.of(context);
  final side = math.max(15.0, (MediaQuery.sizeOf(context).width - 410) / 2);
  bar.hideCurrentSnackBar();
  bar.showSnackBar(
    SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(milliseconds: 2100),
      margin: EdgeInsets.fromLTRB(side, 0, side, 76),
    ),
  );
}

class _WindowFrame extends StatelessWidget {
  const _WindowFrame(
    this.title,
    this.child, {
    this.end,
    this.back,
    this.bottom,
    this.root = false,
  });
  final bool root;
  final String title;
  final Widget child;
  final Widget? end, bottom;
  final VoidCallback? back;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xffdedede),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: ColoredBox(
          color: _paperWhite,
          child: SafeArea(
            child: Column(
              children: [
                SizedBox(
                  height: 62,
                  child: root
                      ? Row(
                          children: [
                            const SizedBox(width: 18),
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -.5,
                                ),
                              ),
                            ),
                            if (end != null) end!,
                            const SizedBox(width: 8),
                          ],
                        )
                      : Stack(
                          alignment: Alignment.center,
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: IconButton(
                                  tooltip: MaterialLocalizations.of(
                                    context,
                                  ).backButtonTooltip,
                                  onPressed:
                                      back ?? () => Navigator.maybePop(context),
                                  icon: const Icon(
                                    Icons.chevron_left_rounded,
                                    size: 26,
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 64,
                              ),
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: -.5,
                                ),
                              ),
                            ),
                            if (end != null)
                              Align(
                                alignment: Alignment.centerRight,
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 9),
                                  child: end,
                                ),
                              ),
                          ],
                        ),
                ),
                Expanded(child: child),
                if (bottom != null) bottom!,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill(this.label, this.icon, this.tap, {this.light = false});
  final String label;
  final IconData icon;
  final VoidCallback? tap;
  final bool light;
  @override
  Widget build(BuildContext context) => _WindowPress(
    child: FilledButton.icon(
      onPressed: tap,
      style: FilledButton.styleFrom(
        foregroundColor: light ? ink : Colors.white,
        backgroundColor: light ? const Color(0xffeeeeed) : ink,
        minimumSize: const Size(0, 48),
        textStyle: const TextStyle(
          fontFamily: 'DM',
          fontFamilyFallback: ['NotoSC'],
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 21, vertical: 16),
      ),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      icon: Icon(icon, size: 18),
      iconAlignment: IconAlignment.end,
    ),
  );
}

class _WindowHome extends StatefulWidget {
  const _WindowHome(this.lib, {super.key, this.articleId});
  final _Library lib;
  final String? articleId;
  @override
  State<_WindowHome> createState() => _WindowHomeState();
}

class _WindowHomeState extends State<_WindowHome> {
  late final _Library lib = widget.lib;
  String tr(String en, String cn) => lib.tr(en, cn);
  final panes = GlobalKey<_WindowPanesState>();
  String? filter;
  final search = TextEditingController();
  // Keep the tapped edition in place until the reader changes interests or reopens the window.
  late List<Obj> edition;
  Obj? linkedArticle;
  bool failed = false, reading = false;
  @override
  void initState() {
    super.initState();
    start();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> start() async {
    try {
      if (widget.articleId == null) {
        await lib.call('world');
        if (!mounted) return;
        edition = lib.articles;
        // Warm the two small illustrations without loading the 3D scene.
        const SvgAssetLoader(
          'assets/candy-town.svg',
        ).loadBytes(context).ignore();
        const SvgAssetLoader(
          'assets/reading-capsule.svg',
        ).loadBytes(context).ignore();
      } else {
        linkedArticle = await lib.call('world_read', {
          'articleId': widget.articleId,
        });
      }
      if (!mounted) return;
      setState(() => failed = false);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> read(String id, String section, BuildContext source) async {
    if (reading) return;
    reading = true;
    final from = _origin(source);
    try {
      final article = await lib.call('world_read', {'articleId': id});
      if (mounted &&
          source.mounted &&
          section ==
              (panes.currentState?.index == 0
                  ? 'for-you'
                  : panes.currentState?.index == 1
                  ? 'explore'
                  : '') &&
          ModalRoute.isCurrentOf(context) == true) {
        await _windowPush(
          context,
          _Reading(lib, article, section: section),
          from: from,
        );
      }
    } catch (_) {
      if (mounted)
        _windowAlert(
          context,
          tr('Could not open this story. Try again.', '文章打开失败，请重试。'),
        );
    } finally {
      reading = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> showShelf(bool notes, BuildContext source) async {
    await _windowPush(
      context,
      _Shelf(lib, notes: notes),
      from: _origin(source),
    );
    if (mounted) setState(() {});
  }

  Future<void> editInterests() async {
    final previous = lib.state;
    final selected = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      constraints: const BoxConstraints(maxWidth: 460),
      showDragHandle: true,
      builder: (_) => _InterestSheet(lib),
    );
    if (!mounted || (selected == null && identical(previous, lib.state)))
      return;
    setState(() {
      edition = lib.articles;
      if (selected != null) {
        search.clear();
        filter = 'q/' + selected;
      }
      if (filter?.startsWith('q/') == true &&
          !lib.directions.contains(filter!.substring(2)))
        filter = null;
    });
    panes.currentState?.select(selected == null ? 0 : 1);
  }

  Widget readingList(bool explore) {
    final query = search.text.trim().toLowerCase();
    final section = explore ? 'explore' : 'for-you';
    final urls = edition.map((item) => item['url']).toSet();
    final all = <Obj>[
      ...edition,
      if (explore && (query.isNotEmpty || filter?.startsWith('q/') == true))
        for (final a in lib.discoveries)
          if (urls.add(a['url'])) a,
    ];
    final records = all
        .where(
          (a) =>
              !explore ||
              ((filter == null ||
                      a['topic'] == filter ||
                      (filter!.startsWith('q/') &&
                          (a['directions'] as List? ?? []).contains(
                            filter!.substring(2),
                          ))) &&
                  [
                    a['title'],
                    a['titleZh'],
                    ...?a['directions'] as List?,
                    a['source'],
                    a['url'],
                    a['summary'],
                    a['summaryZh'],
                    a['topic'],
                    lib.topic(a['topic']),
                  ].whereType<String>().any(
                    (v) => v.toLowerCase().contains(query),
                  )),
        )
        .toList();
    final seen = lib.entries('history').map((e) => e['articleId']).toSet();
    Widget inset(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 21),
      child: child,
    );
    return RefreshIndicator(
      color: ink,
      backgroundColor: Colors.white,
      onRefresh: start,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 17, bottom: Dock.extent + 20),
        key: PageStorageKey('list-$explore-$filter'),
        children: [
          if (explore) ...[
            inset(
              TextField(
                controller: search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: tr('Search stories or topics', '搜索标题、来源或关键词'),
                  prefixIcon: const Icon(Icons.search_rounded, size: 21),
                  suffixIcon: search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: tr('Clear search', '清除搜索'),
                          onPressed: () => setState(search.clear),
                          icon: const Icon(Icons.close, size: 18),
                        ),
                  isDense: true,
                  filled: true,
                  fillColor: const Color(0xfff0f0ef),
                  border: OutlineInputBorder(
                    borderSide: BorderSide.none,
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            _TopicStrip(
              lib: lib,
              selected: filter,
              select: (topic) => setState(() => filter = topic),
            ),
            const SizedBox(height: 6),
          ],
          if (records.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 21),
              child: Text(
                explore
                    ? tr('No matches. Try another topic.', '没有匹配的内容，换个主题试试。')
                    : tr(
                        'No new articles in the last 7 days. Pull to refresh.',
                        '近七天暂无新资讯，下拉刷新。',
                      ),
                textAlign: TextAlign.center,
              ),
            ),
          for (final (i, a) in records.indexed)
            if (i == 0 && !explore)
              inset(
                Builder(
                  builder: (ctx) => _WindowPress(
                    scale: .977,
                    child: InkWell(
                      onTap: () => read(a['id'], section, ctx),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_webStory(a))
                            _StoryPhoto(lib, a, _PhotoSize.lead)
                          else ...[
                            _StoryArt(a, height: 158, section: section),
                            const SizedBox(height: 16),
                          ],
                          Text(
                            '${lib.channel(a)}  /  ${lib.byline(a)}${seen.contains(a['id']) ? tr('  ·  Read', '  ·  已读') : ''}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: _type,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            lib.text(a, 'title'),
                            style: _storyHeading(
                              lib.text(a, 'title'),
                            ).copyWith(height: 1.22),
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (lib.text(a, 'summary').trim().isNotEmpty) ...[
                            const SizedBox(height: 9),
                            Text(
                              lib.text(a, 'summary'),
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                height: 1.45,
                                fontSize: 15,
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          const Divider(height: 1, color: _rule),
                        ],
                      ),
                    ),
                  ),
                ),
              )
            else
              inset(
                _StoryTile(
                  lib,
                  a,
                  (ctx) => read(a['id'], section, ctx),
                  section: section,
                  first: i == 0,
                  seen: seen.contains(a['id']),
                ),
              ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (linkedArticle != null) return _Reading(lib, linkedArticle!);
    if (lib.state == null)
      return _WindowFrame(
        tr('News', '资讯'),
        Center(
          child: failed
              ? _Pill(tr('Retry', '重试'), Icons.refresh_rounded, start)
              : const CircularProgressIndicator(strokeWidth: 2),
        ),
        root: widget.articleId == null,
      );
    return _WindowFrame(
      tr('News', '资讯'),
      _WindowPanes(
        key: panes,
        labels: [tr('For you', '推荐'), tr('Explore', '探索'), tr('Random', '随机')],
        giftHint: lib.hasGift ? tr('Gift waiting', '有未拆的礼物') : null,
        children: [
          readingList(false),
          readingList(true),
          _RandomWindow(
            lib,
            refresh: () {
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
      root: true,
      end: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final notes in [false, true])
            Builder(
              builder: (ctx) => _WindowPress(
                child: IconButton(
                  tooltip: notes
                      ? tr('Journal', '随笔')
                      : tr('Reading history', '阅读记录'),
                  onPressed: () => showShelf(notes, ctx),
                  icon: Icon(
                    notes ? Icons.menu_book_outlined : Icons.history_rounded,
                    size: 22,
                  ),
                ),
              ),
            ),
          _WindowPress(
            child: IconButton(
              tooltip: tr('Reading interests', '阅读兴趣'),
              icon: const Icon(Icons.tune_rounded, size: 22),
              onPressed: editInterests,
            ),
          ),
        ],
      ),
    );
  }
}

class _TopicStrip extends StatefulWidget {
  const _TopicStrip({
    required this.lib,
    required this.selected,
    required this.select,
  });
  final _Library lib;
  final String? selected;
  final ValueChanged<String?> select;

  @override
  State<_TopicStrip> createState() => _TopicStripState();
}

class _TopicStripState extends State<_TopicStrip> {
  final scroll = ScrollController();
  bool before = false, after = false;

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  bool updateEdges(Notification notice) {
    final m = switch (notice) {
      ScrollMetricsNotification n => n.metrics,
      ScrollUpdateNotification n => n.metrics,
      _ => null,
    };
    if (m != null && m.axis == Axis.horizontal) {
      final left = m.extentBefore > .5, right = m.extentAfter > .5;
      if (before != left || after != right)
        setState(() {
          before = left;
          after = right;
        });
    }
    return false;
  }

  Widget arrow(bool next) {
    final edge = next ? Alignment.centerRight : Alignment.centerLeft;
    final tr = widget.lib.tr;
    return Align(
      alignment: edge,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: edge,
            end: -edge,
            colors: [
              _paperWhite,
              _paperWhite,
              _paperWhite.withValues(alpha: 0),
            ],
            stops: const [0, .7, 1],
          ),
        ),
        child: IconButton(
          tooltip: next
              ? tr('More topics', '更多主题')
              : tr('Previous topics', '前面的主题'),
          style: IconButton.styleFrom(hoverColor: Colors.transparent),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 44, height: 44),
          icon: Icon(
            next ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
            size: 20,
          ),
          onPressed: () {
            final p = scroll.position;
            final to = (p.pixels + (next ? 1 : -1) * (p.viewportDimension - 86))
                .clamp(0.0, p.maxScrollExtent);
            final duration = motion(context, 235);
            if (duration == Duration.zero) {
              scroll.jumpTo(to);
            } else {
              scroll.animateTo(to, duration: duration, curve: glide);
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final behavior = ScrollConfiguration.of(context);
    return Stack(
      alignment: Alignment.center,
      children: [
        NotificationListener<Notification>(
          onNotification: updateEdges,
          child: ScrollConfiguration(
            behavior: behavior.copyWith(
              dragDevices: {...behavior.dragDevices, PointerDeviceKind.mouse},
              scrollbars: false,
            ),
            child: SingleChildScrollView(
              key: const PageStorageKey('explore-topics'),
              controller: scroll,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final t in [
                    null,
                    for (final q in widget.lib.directions) 'q/' + q,
                    ..._topics.keys,
                  ])
                    Builder(
                      builder: (ctx) => _topicChip(
                        t == null
                            ? widget.lib.tr('All', '全部')
                            : widget.lib.topic(t),
                        widget.selected == t,
                        () {
                          scroll.position.ensureVisible(
                            ctx.findRenderObject()!,
                            alignment: .5,
                            duration: motion(context, 220),
                            curve: glide,
                          );
                          widget.select(t);
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (before) arrow(false),
        if (after) arrow(true),
      ],
    );
  }
}

Widget _topicChip(
  String label,
  bool active,
  VoidCallback press, {
  double inset = 15,
}) => Builder(
  builder: (context) => Semantics(
    selected: active,
    button: true,
    child: _WindowPress(
      scale: .95,
      child: InkWell(
        onTap: press,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
          child: AnimatedContainer(
            duration: motion(context, 145),
            curve: glide,
            padding: EdgeInsets.symmetric(horizontal: inset, vertical: 7),
            decoration: BoxDecoration(
              color: active ? ink : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: active ? ink : _rule),
            ),
            child: AnimatedDefaultTextStyle(
              duration: motion(context, 145),
              curve: glide,
              style: TextStyle(
                height: 1.3,
                color: active ? Colors.white : ink,
                fontFamily: 'DM',
                fontFamilyFallback: const ['NotoSC'],
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 165),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

class _StoryTile extends StatelessWidget {
  const _StoryTile(
    this.lib,
    this.a,
    this.open, {
    this.section = 'history',
    required this.first,
    this.seen = false,
    this.detail,
  });
  final _Library lib;
  final Obj a;
  final ValueChanged<BuildContext> open;
  final String section;
  final bool first, seen;
  final String? detail;
  bool get leadPhoto => first && section == 'explore' && _webStory(a);

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _WindowPress(
        scale: .973,
        child: InkWell(
          onTap: () => open(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 17),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (leadPhoto) _StoryPhoto(lib, a, _PhotoSize.lead),
                      Text(
                        detail == null
                            ? lib.byline(a)
                            : '$detail  ·  ${a['source']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _type,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        lib.text(a, 'title'),
                        maxLines: MediaQuery.sizeOf(context).width < 360
                            ? 4
                            : 3,
                        overflow: TextOverflow.ellipsis,
                        style: _listTitle(
                          lib.text(a, 'title'),
                          first,
                          seen: seen,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        lib.channel(a) +
                            (seen ? lib.tr('  ·  Read', '  ·  已读') : ''),
                        style: const TextStyle(color: _faint, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (_webStory(a)) ...[
                  if (!leadPhoto)
                    _StoryPhoto(
                      lib,
                      a,
                      detail == null ? _PhotoSize.tile : _PhotoSize.history,
                    ),
                ] else ...[
                  const SizedBox(width: 14),
                  SizedBox(
                    width: 86,
                    child: _StoryArt(a, height: 85, section: section),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      const Divider(height: 1, color: _rule),
    ],
  );
}

class _Reading extends StatelessWidget {
  const _Reading(this.lib, this.a, {this.section = 'reader'});
  final String section;
  final _Library lib;
  final Obj a;
  @override
  Widget build(BuildContext context) {
    final tr = lib.tr;
    final text = lib.text(a, 'body');
    return _WindowFrame(
      lib.topic(a['topic']),
      ListView(
        padding: const EdgeInsets.fromLTRB(22, 7, 22, 29),
        children: [
          if (_webStory(a))
            _StoryPhoto(lib, a, _PhotoSize.reader)
          else ...[
            _StoryArt(a, height: 184, section: section),
            const SizedBox(height: 22),
          ],
          Text(lib.byline(a), style: _type),
          const SizedBox(height: 10),
          Text(
            lib.text(a, 'title'),
            style: _storyHeading(lib.text(a, 'title'), 40),
          ),
          const SizedBox(height: 17),
          Text(
            _webStory(a)
                ? tr('WEB EXCERPT', '网页摘录')
                : tr('READING NOTE', '阅读导览'),
            style: _type,
          ),
          const SizedBox(height: 10),
          SelectableText(
            text,
            style: const TextStyle(fontSize: 16.5, height: 1.68),
          ),
        ],
      ),
      bottom: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 9, 20, 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: () => _openOriginal(a),
                label: Text(
                  tr(
                    MediaQuery.sizeOf(context).width < 360
                        ? 'Original'
                        : 'Read original',
                    '阅读原文',
                  ),
                ),
                icon: const Icon(Icons.north_east_rounded, size: 17),
              ),
              Flexible(
                child: Builder(
                  builder: (ctx) => _Pill(
                    tr('Write a note', '写随笔'),
                    Icons.edit_outlined,
                    () => _windowPush(
                      context,
                      _JournalEditor(lib, source: a, section: section),
                      from: _origin(ctx),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _openOriginal(Obj a) {
  final url = Uri.tryParse(a['url'] ?? '');
  if (url != null &&
      url.scheme == 'https' &&
      url.host.isNotEmpty &&
      url.userInfo.isEmpty)
    web.window.open(url.toString(), '_blank', 'noopener,noreferrer');
}
