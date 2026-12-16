part of 'main.dart';

const _pageInk = Color(0xff405047);
const _pageMuted = Color(0xff748177);
const _pageRule = Color(0xffe5e8e3);

TextStyle _readerSerif(
  double size, {
  double height = 1.6,
  Color color = _pageInk,
}) => TextStyle(
  fontFamily: 'Baskerville',
  fontFamilyFallback: _cardFallback,
  fontSize: size,
  height: height,
  fontWeight: FontWeight.w400,
  fontStyle: FontStyle.normal,
  letterSpacing: 0,
  color: color,
);

String _editionDate(int millis) {
  final d = DateTime.fromMillisecondsSinceEpoch(millis);
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}.${two(d.month)}.${two(d.day)}';
}

class _Reading extends StatefulWidget {
  const _Reading(this.lib, this.a, {this.section = 'reader'});
  final String section;
  final _Library lib;
  final Obj a;
  @override
  State<_Reading> createState() => _ReadingState();
}

class _ReadingState extends State<_Reading> {
  final scroll = ScrollController(keepScrollOffset: false);
  _Library get lib => widget.lib;
  Obj get a => widget.a;
  String tr(String en, String cn) => lib.tr(en, cn);
  List<Obj> get notes =>
      lib.entries('journals').where((e) => e['articleId'] == a['id']).toList();
  late bool journal = widget.section == 'history' && notes.isNotEmpty;
  double edge = 0, dragStart = 0;
  bool moving = false, checked = false;
  ImageProvider? photo;
  bool latePhoto = false;
  Timer? wheelLock;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!checked && _webStory(a)) {
      checked = true;
      final preview = a['coverPreview'] as String?;
      if (preview != null) photo = _photoSource(preview);
      loadPhoto();
    }
  }

  Future<void> loadPhoto() async {
    final image = NetworkImage(_storyPhotoUrl(lib, a['id']));
    bool failed = false;
    await precacheImage(image, context, onError: (_, _) => failed = true);
    if (!mounted || failed) return;
    // Upgrading a preview keeps the same cover and inline photo positions.
    setState(() {
      latePhoto = photo == null &&
          (moving || (scroll.hasClients && scroll.offset > 0));
      photo = image;
    });
  }

  @override
  void dispose() {
    wheelLock?.cancel();
    scroll.dispose();
    super.dispose();
  }

  Future<void> travel(double y) async {
    if (!scroll.hasClients || moving) return;
    moving = true;
    try {
      if (MediaQuery.disableAnimationsOf(context)) {
        scroll.jumpTo(y);
      } else {
        await scroll.animateTo(
          y,
          duration: const Duration(milliseconds: 480),
          curve: Curves.easeOutCubic,
        );
      }
    } finally {
      moving = false;
    }
  }

  // Claim just the gesture that turns the cover. Normal scrolling resumes in the article.
  void wheel(PointerScrollEvent event) {
    final d = event.scrollDelta;
    if (d.dy.abs() <= d.dx.abs() || !scroll.hasClients) return;
    if (wheelLock == null &&
        !moving &&
        (d.dy <= 0 || scroll.offset >= edge - 1))
      return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      wheelLock?.cancel();
      wheelLock = Timer(
        const Duration(milliseconds: 160),
        () => wheelLock = null,
      );
      if (!moving && scroll.offset < edge - 1 && d.dy > 0) travel(edge);
    });
  }

  bool drag(ScrollNotification n) {
    if (n.depth != 0 || moving) return false;
    if (n is ScrollStartNotification) dragStart = n.metrics.pixels;
    if (n is ScrollUpdateNotification &&
        n.dragDetails != null &&
        dragStart < edge - 1 &&
        n.metrics.pixels - dragStart >= 36 &&
        n.metrics.pixels < edge) {
      travel(edge);
    }
    return false;
  }

  void tab(bool value) {
    setState(() => journal = value);
    scroll.jumpTo(edge);
  }

  Future<void> edit(BuildContext from, [Obj? entry]) async {
    final previous = notes;
    await _windowPush(
      context,
      _JournalEditor(
        lib,
        entry: entry,
        source: entry == null ? a : null,
        section: widget.section,
      ),
      from: _origin(from),
    );
    if (!mounted) return;
    final current = notes;
    if (current.isEmpty && journal) {
      tab(false);
    } else if (current.length > previous.length) {
      tab(true);
    } else {
      setState(() {});
    }
  }

  Widget sectionTab(String label, bool selected, VoidCallback? onTap) =>
      Semantics(
        selected: selected,
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.only(right: 22, top: 16, bottom: 12),
            child: AnimatedContainer(
              duration: motion(context, 190),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    width: 1.2,
                    color: selected
                        ? const Color(0xff637361)
                        : Colors.transparent,
                  ),
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: selected
                      ? _pageInk
                      : onTap == null
                      ? const Color(0xffa5afa7)
                      : _pageMuted,
                ),
              ),
            ),
          ),
        ),
      );

  Widget action(
    String label,
    IconData icon,
    void Function(BuildContext) onTap,
  ) => Builder(
    builder: (ctx) => TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: _pageInk,
        textStyle: const TextStyle(fontSize: 13),
        minimumSize: const Size(44, 46),
        padding: const EdgeInsets.symmetric(horizontal: 7),
      ),
      onPressed: () => onTap(ctx),
      icon: Icon(icon, size: 16),
      label: Text(label),
    ),
  );

  Widget article(double height) {
    final body = lib.text(a, 'body').trim();
    final summary = lib.text(a, 'summary').trim();
    final prefix = summary.replaceFirst(RegExp(r'(…|\.{3})$'), '').trimRight();
    final web = _webStory(a);
    final separate =
        web &&
        prefix.isNotEmpty &&
        !body.startsWith(prefix) &&
        !summary.startsWith(body);
    final sourceLabel = !web
        ? tr('Reading guide', '阅读导览')
        : (separate || body.length > summary.length && summary.isNotEmpty)
        ? tr('Excerpt', '部分原文')
        : tr('Summary', '来源摘要');
    final date = a['publishedAt'];
    final linked = notes;
    final prose = _readerSerif(15.5, height: 2, color: const Color(0xff48564d));
    final text = SelectableText(body.isEmpty ? summary : body, style: prose);
    const meta = TextStyle(
      fontSize: 11.5,
      color: _pageMuted,
      letterSpacing: .2,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 86),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(lib.text(a, 'title'), style: _readerSerif(23, height: 1.54)),
            const SizedBox(height: 23),
            Row(
              children: [
                if (date is int) ...[
                  Text(_editionDate(date), style: meta),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text(
                    a['source'],
                    style: meta,
                    textAlign: date is int ? TextAlign.right : TextAlign.left,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Divider(height: 1, color: _pageRule),
            Wrap(
              children: [
                sectionTab(sourceLabel, !journal, () => tab(false)),
                sectionTab(
                  linked.isEmpty
                      ? tr('Journal · None', '随笔 · 暂无')
                      : tr(
                          'Journal · ${linked.length}',
                          '随笔 · ${linked.length}',
                        ),
                  journal,
                  linked.isEmpty ? null : () => tab(true),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (!journal) ...[
              if (separate) ...[
                Text(tr('Source summary', '来源摘要'), style: meta),
                const SizedBox(height: 8),
                SelectableText(summary, style: prose),
                const SizedBox(height: 18),
                const Divider(height: 1, color: _pageRule),
                const SizedBox(height: 26),
              ],
              if (latePhoto) ...[text, const SizedBox(height: 24)],
              if (photo != null) ...[
                _PhotoLink(
                  _storyPhotoUrl(lib, a['id']),
                  tr('Close', '关闭'),
                  radius: 3,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: Image(
                      image: photo!,
                      width: double.infinity,
                      fit: BoxFit.fitWidth,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ] else if (!web) ...[
                _StoryArt(a, height: 184, section: widget.section),
                const SizedBox(height: 22),
              ],
              if (!latePhoto) text,
              const SizedBox(height: 36),
              Center(
                child: Text('·', style: _readerSerif(24, color: _pageMuted)),
              ),
              Center(
                child: Text(
                  tr('A moment to pause.', '读到这里，停一会儿。'),
                  style: _readerSerif(11, color: _pageMuted),
                ),
              ),
              const SizedBox(height: 32),
            ] else
              for (final note in linked) ...[
                Text(note['title'], style: _readerSerif(20)),
                const SizedBox(height: 8),
                if ((note['quote'] ?? '').isNotEmpty) _excerpt(note['quote']),
                SelectableText(note['body'], style: prose),
                action(
                  tr('Edit note', '编辑随笔'),
                  Icons.edit_outlined,
                  (ctx) => edit(ctx, note),
                ),
                const Divider(height: 32, color: _pageRule),
              ],
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 10,
              children: [
                action(
                  tr('Read original', '阅读原文'),
                  Icons.north_east_rounded,
                  (_) => _openOriginal(a),
                ),
                action(tr('Write a note', '写随笔'), Icons.edit_outlined, edit),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xffdedede),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: ColoredBox(
          color: const Color(0xfffdfdfb),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (ctx, box) {
                final height = box.maxHeight;
                edge = photo == null || latePhoto
                    ? math.max(280.0, height * .48)
                    : height;
                final host =
                    Uri.tryParse(
                      a['url'] ?? '',
                    )?.host.replaceFirst(RegExp(r'^www\.'), '') ??
                    '';
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Focus(
                      autofocus: true,
                      onKeyEvent: (_, event) {
                        if (event is! KeyDownEvent)
                          return KeyEventResult.ignored;
                        if (event.logicalKey == LogicalKeyboardKey.escape) {
                          Navigator.maybePop(context);
                          return KeyEventResult.handled;
                        }
                        if (scroll.hasClients &&
                            scroll.offset < edge - 1 &&
                            const [
                              LogicalKeyboardKey.arrowDown,
                              LogicalKeyboardKey.pageDown,
                              LogicalKeyboardKey.space,
                            ].contains(event.logicalKey)) {
                          travel(edge);
                          return KeyEventResult.handled;
                        }
                        return KeyEventResult.ignored;
                      },
                      child: NotificationListener<ScrollNotification>(
                        onNotification: drag,
                        child: SingleChildScrollView(
                          controller: scroll,
                          child: Listener(
                            onPointerSignal: (event) {
                              if (event is PointerScrollEvent) wheel(event);
                            },
                            child: Column(
                              children: [
                                SizedBox(
                                  height: edge,
                                  child: GestureDetector(
                                    onTap: () => travel(edge),
                                    child: _ReadingCover(
                                      title: lib.text(a, 'title'),
                                      source: host.isEmpty ? a['source'] : host,
                                      photo: photo,
                                    ),
                                  ),
                                ),
                                article(height),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    ListenableBuilder(
                      listenable: scroll,
                      builder: (ctx, _) {
                        final offset = scroll.hasClients ? scroll.offset : 0.0;
                        final opacity = (1 - offset / 120).clamp(0.0, 1.0);
                        return Stack(
                          children: [
                            if (opacity > 0)
                              Positioned(
                                top: 12,
                                left: 10,
                                child: Opacity(
                                  opacity: opacity,
                                  child: IconButton(
                                    tooltip: tr('Back', '返回'),
                                    onPressed: () =>
                                        Navigator.maybePop(context),
                                    icon: Icon(
                                      Icons.arrow_back_rounded,
                                      size: 20,
                                      color: photo == null
                                          ? _pageInk
                                          : Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            _ToTop(
                              visible: offset > 160,
                              zh: lib.zh,
                              onTap: () => travel(0),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}
