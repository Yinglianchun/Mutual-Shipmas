part of 'main.dart';

class _InterestSheet extends StatefulWidget {
  const _InterestSheet(this.lib);
  final _Library lib;

  @override
  State<_InterestSheet> createState() => _InterestSheetState();
}

class _InterestSheetState extends State<_InterestSheet> {
  final input = TextEditingController();
  final focus = FocusNode();
  _Library get lib => widget.lib;
  String tr(String en, String zh) => lib.tr(en, zh);
  List<String> get directions =>
      List<String>.from(lib.state!['directions'] ?? []);
  String? editing, finding, error;
  bool busy = false;
  bool get daily => lib.path == '/api';

  @override
  void dispose() {
    input.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<bool> save(String op, Obj args, {String? query}) async {
    if (busy) return false;
    setState(() {
      busy = true;
      finding = query;
      error = null;
    });
    try {
      await lib.call(op, args);
      return true;
    } catch (_) {
      error = tr('Couldn’t save this change. Try again.', '没能保存，请重试。');
      return false;
    } finally {
      if (mounted)
        setState(() {
          busy = false;
          finding = null;
        });
    }
  }

  void resetField([String? q]) {
    setState(() {
      editing = q;
      input.text = q ?? '';
      error = null;
    });
    if (q != null) focus.requestFocus();
  }

  Future<void> add({bool close = false}) async {
    if (busy) return;
    final q = input.text.trim();
    if (q.isEmpty && editing != null) {
      setState(
        () => error = tr('Enter a topic or cancel editing.', '输入方向，或取消修改。'),
      );
      return;
    }
    if (q.isNotEmpty && q != editing) {
      String key(String v) => v.toLowerCase().replaceAll(RegExp(r'\s+'), '');
      final next = directions;
      if (next.any((v) => v != editing && key(v) == key(q))) {
        setState(() => error = tr('Already in your list.', '这个方向已经添加过了。'));
        return;
      }
      if (q.runes.length > 240) {
        setState(() => error = tr('Use up to 240 characters.', '方向最多 240 个字。'));
        return;
      }
      if (editing != null) {
        next[next.indexOf(editing!)] = q;
      } else {
        next.insert(0, q);
      }
      if (!await save('world_interests', {'directions': next}) || !mounted)
        return;
    }
    if (!close && q.isEmpty) {
      focus.requestFocus();
      return;
    }
    resetField();
    focus.unfocus();
    if (close) Navigator.pop(context);
  }

  Future<void> find(String q) async {
    focus.unfocus();
    final options = List<String>.from(
      lib.state!['searchProviders'] ?? ['wikipedia'],
    );
    var provider = options.first;
    final lang = RegExp(r'[\u3400-\u9fff]').hasMatch(q)
        ? 'zh'
        : RegExp('[a-zA-Z]').hasMatch(q)
        ? 'en'
        : lib.zh
        ? 'zh'
        : 'en';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => Dialog(
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          constraints: const BoxConstraints(maxWidth: 380),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  daily
                      ? tr('Follow online?', '每天联网查找？')
                      : tr('Search online?', '联网查找？'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 20,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xfff5f5f4),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    q,
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 16,
                    ),
                  ),
                ),
                if (options.length > 1)
                  Wrap(
                    children: [
                      for (final id in options)
                        _topicChip(
                          service(id),
                          id == provider,
                          () => update(() => provider = id),
                        ),
                    ],
                  ),
                const SizedBox(height: 14),
                Text(
                  tr(
                    'Only this phrase and search language go to ' +
                        service(provider) +
                        '. Your chats, journal and profile stay private.',
                    '只向' + service(provider) + '发送上面的检索词和搜索语言。聊天、随笔和个人资料不会发送。',
                  ),
                  style: const TextStyle(fontSize: 14, height: 1.5),
                ),
                const SizedBox(height: 8),
                Text(
                  daily
                      ? tr(
                          'Search now and once a day. Stop anytime in Reading interests.',
                          '现在查找，以后每天更新一次。随时可在阅读兴趣中停止。',
                        )
                      : tr(
                          'One search for this session. No automatic updates.',
                          '本次只查找一次，不会自动更新。',
                        ),
                  style: const TextStyle(
                    fontSize: 13,
                    color: _faint,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: Text(tr('Cancel', '取消')),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: _Pill(
                        daily ? tr('Follow', '确认订阅') : tr('Search now', '确认查找'),
                        Icons.north_east_rounded,
                        () => Navigator.pop(ctx, true),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    await save('world_follow', {
      'query': q,
      'provider': provider,
      'lang': lang,
      'confirmed': true,
    }, query: q);
  }

  String service(String id) =>
      id == 'wikipedia' ? tr('Wikipedia', '维基百科') : 'Tavily';

  Widget directionRow(String q) {
    final job = lib.entries('online').where((a) => a['query'] == q).firstOrNull;
    final loading = finding == q;
    final count = job?['count'] ?? 0;
    final status = loading
        ? tr('Looking for articles…', '正在查找文章…')
        : job == null
        ? tr('Library only', '仅匹配站内文章')
        : job['error'] == true
        ? daily
              ? tr('Failed · Retrying daily', '查找失败 · 明天自动重试')
              : tr('Search failed', '查找失败')
        : job['checkedAt'] == 0
        ? tr('Searching…', '正在查找…')
        : service(job['provider']) +
              ' · ' +
              (count == 0
                  ? tr('No results', '暂无结果')
                  : tr('$count found', '$count 篇'));
    return Row(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  q,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  status,
                  style: const TextStyle(color: _faint, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ),
        if (loading)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox.square(
              dimension: 17,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        else if (job == null || job['error'] == true || count == 0)
          TextButton.icon(
            onPressed: busy ? null : () => find(q),
            icon: const Icon(Icons.public_rounded, size: 16),
            label: Text(
              job == null ? tr('Search online', '联网查找') : tr('Retry', '重试'),
            ),
          )
        else if (daily)
          TextButton(
            onPressed: busy ? null : () => save('world_unfollow', {'query': q}),
            child: Text(tr('Stop', '停止联网')),
          ),
        PopupMenuButton<String>(
          enabled: !busy,
          tooltip: tr('Manage topic', '管理方向'),
          icon: const Icon(Icons.more_horiz_rounded),
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          onSelected: (action) async {
            if (action == 'edit') {
              resetField(q);
              return;
            }
            if (action == 'stop') {
              await save('world_unfollow', {'query': q});
              return;
            }
            if (action == 'find') {
              await find(q);
              return;
            }
            if (await save('world_interests', {
                  'directions': directions..remove(q),
                }) &&
                mounted &&
                editing == q)
              resetField();
          },
          itemBuilder: (_) => [
            if (job != null) ...[
              PopupMenuItem(
                value: 'find',
                child: Text(tr('Search again', '重新查找')),
              ),
              PopupMenuItem(
                value: 'stop',
                child: Text(
                  daily
                      ? tr('Stop online updates', '停止联网更新')
                      : tr('Clear web results', '清除联网结果'),
                ),
              ),
            ],
            PopupMenuItem(value: 'edit', child: Text(tr('Edit topic', '修改方向'))),
            PopupMenuItem(
              value: 'delete',
              child: Text(tr('Remove topic', '删除方向')),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final picked = lib.interests;
    final list = directions;
    final editingOnline =
        editing != null &&
        lib.entries('online').any((j) => j['query'] == editing);
    return PopScope(
      canPop: !busy,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .78,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 0, 10, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr('Reading interests', '阅读兴趣'),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: busy ? null : () => add(close: true),
                        child: Text(
                          tr('Done', '完成'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 0, 22, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(
                            'Topics you pick appear first in For you.',
                            '喜欢的主题会优先出现在「推荐」里。',
                          ),
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: _faint,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 9),
                        Wrap(
                          children: [
                            for (final t in _topics.keys)
                              _topicChip(
                                lib.topic(t),
                                picked.contains(t),
                                () {
                                  if (busy) return;
                                  if (!picked.add(t)) picked.remove(t);
                                  save('world_interests', {
                                    'topics': picked.toList(),
                                  });
                                },
                                inset: lib.zh
                                    ? ((MediaQuery.sizeOf(context).width - 44) /
                                                  10 -
                                              21)
                                          .clamp(7.0, 12.0)
                                    : 15,
                              ),
                          ],
                        ),
                        const Divider(color: _rule, height: 34),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                tr('My topics', '自选方向'),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (editing != null)
                              TextButton(
                                onPressed: busy ? null : () => resetField(),
                                child: Text(tr('Cancel edit', '取消修改')),
                              )
                            else
                              Text(
                                list.length.toString() + ' / 12',
                                style: const TextStyle(
                                  color: _faint,
                                  fontSize: 12.5,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          editingOnline
                              ? tr(
                                  'Editing clears web results and stops any updates.',
                                  '修改后会停止原方向的联网更新，并清除未读结果。',
                                )
                              : tr(
                                  'Saved here first. You decide what to search online.',
                                  '先匹配站内文章。每个方向都由你单独确认是否联网。',
                                ),
                          style: const TextStyle(
                            fontSize: 13,
                            color: _faint,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (list.length < 12 || editing != null)
                          TextField(
                            controller: input,
                            focusNode: focus,
                            readOnly: busy,
                            onSubmitted: (_) => add(),
                            textInputAction: TextInputAction.done,
                            style: const TextStyle(fontSize: 15),
                            decoration: InputDecoration(
                              hintText: tr('e.g. Whale song', '输入一个方向，比如雨燕'),
                              hintStyle: const TextStyle(
                                color: Color(0xff797976),
                                fontSize: 14,
                              ),
                              filled: true,
                              fillColor: const Color(0xfff3f3f2),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding: const EdgeInsets.fromLTRB(
                                15,
                                14,
                                4,
                                14,
                              ),
                              suffixIcon: IconButton(
                                tooltip: editing == null
                                    ? tr('Add topic', '添加方向')
                                    : tr('Save topic', '保存方向'),
                                onPressed: busy ? null : () => add(),
                                icon: Icon(
                                  editing == null
                                      ? Icons.add_circle_rounded
                                      : Icons.check_circle_rounded,
                                  size: 27,
                                  color: ink,
                                ),
                              ),
                            ),
                          ),
                        if (error != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              error!,
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xff934038),
                              ),
                            ),
                          ),
                        const SizedBox(height: 6),
                        for (final q in list) ...[
                          directionRow(q),
                          if (q != list.last)
                            const Divider(height: 1, color: _rule),
                        ],
                      ],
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
