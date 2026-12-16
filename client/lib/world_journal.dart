part of 'main.dart';

class _SourceCard extends StatelessWidget {
  const _SourceCard(
    this.a,
    this.zh, {
    this.open,
    this.cover = false,
    this.section,
  });
  final String? section;
  final Obj a;
  final bool zh, cover;
  final VoidCallback? open;
  @override
  Widget build(BuildContext context) => Press(
    scale: .98,
    child: Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: const BorderSide(color: _rule),
      ),
      child: InkWell(
        onTap: open ?? () => _openOriginal(a),
        child: Column(
          children: [
            if (cover && !_webStory(a))
              _StoryArt(a, height: 104, section: section),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _local(a, 'title', zh),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          a['source'],
                          style: const TextStyle(color: _faint, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    open == null
                        ? Icons.north_east_rounded
                        : Icons.chevron_right_rounded,
                    size: 20,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SharedJournal extends StatelessWidget {
  const _SharedJournal(this.note, this.zh, this.open);
  final Obj note;
  final bool zh;
  final void Function(String, BuildContext) open;
  @override
  Widget build(BuildContext context) {
    final Obj? a = note['article'];
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10, bottom: 4),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xfff5f5f3),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.menu_book_rounded, size: 15, color: _faint),
              const SizedBox(width: 7),
              Text(zh ? '随笔' : 'FROM THE JOURNAL', style: _type),
            ],
          ),
          const SizedBox(height: 9),
          Text(note['title'], style: _storyHeading(note['title'], 29)),
          const SizedBox(height: 7),
          if ((note['quote'] ?? '').isNotEmpty) _excerpt(note['quote']),
          SelectableText(
            note['body'],
            style: const TextStyle(fontSize: 14.5, height: 1.46),
          ),
          if (a != null) ...[
            const SizedBox(height: 12),
            Builder(
              builder: (ctx) => _SourceCard(
                a,
                zh,
                open: _webStory(a) ? null : () => open(a['id'], ctx),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Widget _excerpt(String quote) => Container(
  padding: const EdgeInsets.only(left: 12),
  margin: const EdgeInsets.symmetric(vertical: 10),
  decoration: const BoxDecoration(
    border: Border(left: BorderSide(width: 2, color: Color(0xffbabab6))),
  ),
  child: Text(
    quote,
    style: const TextStyle(height: 1.5, color: _faint, fontSize: 14.5),
  ),
);

Widget _visibilityLabel(_Library lib, bool shared) => Expanded(
  child: Row(
    mainAxisAlignment: MainAxisAlignment.end,
    children: [
      const SizedBox(width: 10),
      Icon(
        shared ? Icons.visibility_outlined : Icons.lock_outline_rounded,
        size: 15,
        color: _faint,
      ),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          shared ? lib.name : lib.tr('Only me', '仅自己'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13, color: _faint),
        ),
      ),
    ],
  ),
);

class _Shelf extends StatefulWidget {
  const _Shelf(this.lib, {required this.notes, this.picking = false});
  final _Library lib;
  final bool notes, picking;
  @override
  State<_Shelf> createState() => _ShelfState();
}

class _ShelfState extends State<_Shelf> {
  _Library get lib => widget.lib;
  String tr(String en, String cn) => lib.tr(en, cn);
  Future<void> edit(BuildContext source, [Obj? entry]) async {
    await _windowPush(
      context,
      _JournalEditor(lib, entry: entry),
      from: _origin(source),
    );
    if (mounted) setState(() {});
  }

  bool opening = false;
  Future<void> choose(Obj row, BuildContext source) async {
    if (widget.picking) {
      Navigator.pop(context, lib.article(row['articleId']));
      return;
    }
    if (opening) return;
    opening = true;
    final from = _origin(source);
    try {
      final a = await lib.call('world_read', {'articleId': row['articleId']});
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        await _windowPush(
          context,
          _Reading(lib, a, section: 'history'),
          from: from,
        );
      }
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) _windowAlert(context, tr('Try again.', '请重试。'));
    } finally {
      opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final notes = widget.notes;
    final rows = lib.entries(notes ? 'journals' : 'history');
    return _WindowFrame(
      notes
          ? tr('Journal', '随笔')
          : widget.picking
          ? tr('Cite a story', '引用文章')
          : tr('History', '阅读记录'),
      Column(
        children: [
          const Divider(height: 1, color: _rule),
          if (notes)
            Padding(
              padding: const EdgeInsets.fromLTRB(21, 16, 21, 2),
              child: Row(
                children: [
                  const Icon(Icons.lock_outline, size: 15, color: _faint),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      tr(
                        'Only the notes you choose are visible to ${lib.name}.',
                        '只有你选中的随笔，${lib.name} 才能看到。',
                      ),
                      style: const TextStyle(color: _faint, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: rows.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            notes
                                ? Icons.menu_book_rounded
                                : Icons.history_rounded,
                            size: 36,
                            color: _faint,
                          ),
                          const SizedBox(height: 17),
                          Text(
                            notes
                                ? tr('A page of your own', '给自己留一页')
                                : tr('Nothing read yet', '还没有阅读记录'),
                            textAlign: TextAlign.center,
                            style: _book(lib.zh, 33),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            notes
                                ? tr(
                                    'Write freely. Only you can see a note until you let ${lib.name} read it.',
                                    '随笔默认私密。你可以单独选一篇给 ${lib.name} 读。',
                                  )
                                : tr(
                                    'Open a story in News to see it here.',
                                    '在资讯打开一篇文章，就能在这里找到它。',
                                  ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(height: 1.52, color: _faint),
                          ),
                        ],
                      ),
                    ),
                  )
                : _NewsList(
                    zh: lib.zh,
                    dock: false,
                    padding: const EdgeInsets.fromLTRB(22, 0, 22, 72),
                    children: [
                      for (final (i, row) in rows.indexed)
                        if (!notes)
                          _StoryTile(
                            lib,
                            lib.article(row['articleId']),
                            (ctx) => choose(row, ctx),
                            first: i == 0,
                            detail: _wDate(row['openedAt'], lib.zh),
                          )
                        else
                          Builder(
                            builder: (ctx) => _WindowPress(
                              scale: .98,
                              child: InkWell(
                                onTap: () => edit(ctx, row),
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 21),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            _wDate(row['createdAt'], lib.zh),
                                            style: _type,
                                          ),
                                          _visibilityLabel(lib, row['shared']),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        row['title'],
                                        style: _listTitle(i == 0),
                                        maxLines: i == 0 ? 3 : 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 7),
                                      Text(
                                        row['body'],
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(height: 1.55),
                                      ),
                                      if (row['articleId'] != null)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 12,
                                          ),
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons.link_rounded,
                                                size: 16,
                                                color: _faint,
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  lib.text(
                                                    lib.article(
                                                      row['articleId'],
                                                    ),
                                                    'title',
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: _faint,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      const SizedBox(height: 22),
                                      const Divider(height: 1, color: _rule),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
          ),
        ],
      ),
      end: notes
          ? Builder(
              builder: (ctx) => IconButton(
                tooltip: tr('New note', '写随笔'),
                icon: const Icon(Icons.edit_square, size: 21),
                onPressed: () => edit(ctx),
              ),
            )
          : null,
      bottom: notes
          ? Padding(
              padding: const EdgeInsets.only(bottom: 22, top: 7),
              child: Builder(
                builder: (ctx) => _Pill(
                  tr('New note', '写随笔'),
                  Icons.add_rounded,
                  () => edit(ctx),
                ),
              ),
            )
          : null,
    );
  }
}

class _JournalEditor extends StatefulWidget {
  const _JournalEditor(this.lib, {this.entry, this.source, this.section});
  final String? section;
  final _Library lib;
  final Obj? entry, source;
  @override
  State<_JournalEditor> createState() => _JournalEditorState();
}

class _JournalEditorState extends State<_JournalEditor> {
  _Library get lib => widget.lib;
  Obj? get original => widget.entry;
  String tr(String en, String cn) => lib.tr(en, cn);
  late final title = TextEditingController(text: original?['title']);
  late final body = TextEditingController(text: original?['body']);
  late String quote = original?['quote'] ?? '';
  late bool shared = original?['shared'] ?? false;
  late Obj? article =
      widget.source ??
      (original?['articleId'] == null
          ? null
          : lib.article(original!['articleId']));
  bool busy = false;
  bool get dirty =>
      title.text != (original?['title'] ?? '') ||
      body.text != (original?['body'] ?? '') ||
      shared != (original?['shared'] ?? false) ||
      quote != (original?['quote'] ?? '') ||
      article?['id'] != (original?['articleId'] ?? widget.source?['id']);
  @override
  void dispose() {
    title.dispose();
    body.dispose();
    super.dispose();
  }

  Future<bool> confirm(String question, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(question),
          backgroundColor: Colors.white,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Cancel', '取消')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> leave() async {
    if (busy) return;
    if (!dirty ||
        await confirm(
          tr('Discard unsaved changes?', '放弃还没保存的更改？'),
          tr('Discard', '放弃更改'),
        )) {
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> commit({bool remove = false}) async {
    if (busy) return;
    if (remove) {
      if (!await confirm(
            tr('Delete this journal entry?', '删除这篇随笔？'),
            tr('Delete', '删除'),
          ) ||
          !mounted)
        return;
    } else if (title.text.trim().isEmpty || body.text.trim().isEmpty) {
      _windowAlert(
        context,
        tr('Give your note a title and a few words.', '请写上标题和随笔正文。'),
      );
      return;
    }
    setState(() => busy = true);
    try {
      await lib.call(remove ? 'journal_delete' : 'journal_save', {
        if (original != null) 'id': original!['id'],
        if (!remove) ...{
          'title': title.text.trim(),
          'body': body.text.trim(),
          'articleId': article?['id'],
          'quote': quote,
          'shared': shared,
        },
      });
      if (!mounted) return;
      Navigator.pop(context);
      _windowAlert(
        context,
        remove
            ? tr('Note deleted', '随笔已删除')
            : shared
            ? tr('Saved for you and ${lib.name}', '已保存，你和 ${lib.name} 可见')
            : tr('Saved to your private journal', '已存入私密随笔'),
      );
    } catch (_) {
      if (mounted) {
        setState(() => busy = false);
        _windowAlert(
          context,
          tr('Could not save this change. Try again.', '保存失败，内容还在，请重试。'),
        );
      }
    }
  }

  Future<void> cite() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final entry = await _windowPush<Obj>(
      context,
      _Shelf(lib, notes: false, picking: true),
    );
    if (entry != null && mounted)
      setState(() {
        article = entry;
        quote = '';
      });
  }

  Future<void> pickQuote() async {
    FocusManager.instance.primaryFocus?.unfocus();
    Obj full = article!;
    // History metadata is enough for an attribution, but quoting requires the reading text.
    if (full['body'] == null) {
      try {
        full = await lib.call('world_read', {'articleId': full['id']});
      } catch (_) {
        if (mounted)
          _windowAlert(context, tr('Could not load the text.', '正文载入失败。'));
        return;
      }
    }
    if (!mounted || article?['id'] != full['id']) return;
    final sentences = lib
        .text(full, 'body')
        .split(RegExp(r'(?<=[。！？.!?])\s*|\n+'))
        .expand(_quoteParts);
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      constraints: BoxConstraints(
        maxWidth: 460,
        maxHeight: MediaQuery.sizeOf(context).height * .78,
      ),
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
          children: [
            Text(
              _webStory(full)
                  ? tr('Quote the web excerpt', '从网页摘录中选句')
                  : tr('Quote a reading note', '摘录导览中的句子'),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
            ),
            const SizedBox(height: 14),
            for (final line in sentences)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  line,
                  style: const TextStyle(fontSize: 15.5, height: 1.5),
                ),
                trailing: const Icon(Icons.add, size: 18),
                onTap: () => Navigator.pop(ctx, line),
              ),
            if (quote.isNotEmpty)
              TextButton(
                onPressed: () => Navigator.pop(ctx, ''),
                child: Text(tr('Remove quote', '移除摘录')),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted)
      setState(() {
        article = full;
        quote = picked;
      });
  }

  @override
  Widget build(BuildContext context) {
    final a = article;
    final titleStyle = title.text.isEmpty
        ? _book(lib.zh, 39)
        : _storyHeading(title.text, 39);
    return PopScope(
      canPop: !busy && !dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) leave();
      },
      child: _WindowFrame(
        tr('Journal', '随笔'),
        ListView(
          padding: const EdgeInsets.fromLTRB(23, 14, 23, 20),
          children: [
            Row(
              children: [
                Text(
                  _wDate(
                    original?['createdAt'] ??
                        DateTime.now().millisecondsSinceEpoch,
                    lib.zh,
                  ),
                  style: _type,
                ),
                _visibilityLabel(lib, shared),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: title,
              onChanged: (_) => setState(() {}),
              enabled: !busy,
              maxLength: 100,
              minLines: 1,
              maxLines: 3,
              textInputAction: TextInputAction.next,
              style: titleStyle,
              decoration: InputDecoration(
                border: InputBorder.none,
                isDense: true,
                counterText: '',
                hintText: tr('Title', '标题'),
                hintStyle: titleStyle.copyWith(color: Colors.black38),
              ),
            ),
            TextField(
              controller: body,
              onChanged: (_) => setState(() {}),
              enabled: !busy,
              maxLength: 2000,
              minLines: 4,
              maxLines: null,
              style: const TextStyle(fontSize: 16.5, height: 1.57),
              decoration: InputDecoration(
                border: InputBorder.none,
                counterStyle: const TextStyle(fontSize: 11),
                hintText: tr('What stayed with you?', '哪一个瞬间留在了心里？'),
              ),
            ),
            if (quote.isNotEmpty) _excerpt(quote),
            if (a != null) ...[
              Row(
                children: [
                  const Icon(Icons.link_rounded, size: 17, color: _faint),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(tr('READING SOURCE', '阅读来源'), style: _type),
                  ),
                  IconButton(
                    tooltip: tr('Remove source', '移除来源'),
                    onPressed: busy
                        ? null
                        : () => setState(() {
                            article = null;
                            quote = '';
                          }),
                    icon: const Icon(Icons.close_rounded, size: 16),
                  ),
                ],
              ),
              _SourceCard(a, lib.zh, cover: true, section: widget.section),
            ],
            const SizedBox(height: 20),
            const Divider(height: 1, color: _rule),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: Colors.white,
              activeTrackColor: ink,
              value: shared,
              onChanged: busy ? null : (v) => setState(() => shared = v),
              title: Text(
                tr('Let ${lib.name} read this', '让 ${lib.name} 读这篇随笔'),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
              subtitle: Text(
                lib.path == '/guest'
                    ? tr(
                        'Guest preview only. No external AI is connected.',
                        '试玩模式只模拟共享，没有接入外部 AI。',
                      )
                    : tr(
                        'Only this AI can access it via MCP. Nothing is posted to Moments.',
                        '只向这个 AI 的 MCP 开放阅读，不会发布到好友圈。',
                      ),
                style: const TextStyle(
                  fontSize: 12.5,
                  color: _faint,
                  height: 1.45,
                ),
              ),
            ),
            if (original?['shared'] == true && !shared)
              Text(
                tr(
                  'Access ends when you save. Anything already read may be retained.',
                  '保存后停止共享。AI 已经读过的内容无法收回。',
                ),
                style: const TextStyle(fontSize: 12.5, color: _faint),
              ),
          ],
        ),
        back: leave,
        end: TextButton(
          onPressed: busy ? null : commit,
          child: Text(
            tr('Save', '保存'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        bottom: Container(
          padding: const EdgeInsets.fromLTRB(14, 5, 14, 9),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: _rule)),
          ),
          child: Row(
            children: [
              TextButton.icon(
                icon: const Icon(Icons.link_rounded, size: 19),
                label: Text(
                  a == null ? tr('Cite', '引用文章') : tr('Change', '换一篇'),
                ),
                onPressed: busy ? null : cite,
              ),
              if (a != null)
                TextButton.icon(
                  icon: const Icon(Icons.format_quote_rounded, size: 21),
                  label: Text(tr('Quote', '摘录')),
                  onPressed: busy ? null : pickQuote,
                ),
              const Spacer(),
              if (original != null)
                IconButton(
                  tooltip: tr('Delete', '删除'),
                  onPressed: busy ? null : () => commit(remove: true),
                  icon: const Icon(Icons.delete_outline_rounded, size: 20),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// Web excerpts can be a single unpunctuated paragraph. Keep each selection
// within the journal's limit without cutting a character in half.
Iterable<String> _quoteParts(String line) sync* {
  var rest = line.trim();
  while (rest.length > 500) {
    var cut = rest.lastIndexOf(' ', 500);
    if (cut < 250) {
      cut = 500;
      if (RegExp(r'[\uD800-\uDBFF]').hasMatch(rest[cut - 1])) cut--;
    }
    yield rest.substring(0, cut).trimRight();
    rest = rest.substring(cut).trimLeft();
  }
  if (rest.isNotEmpty) yield rest;
}
