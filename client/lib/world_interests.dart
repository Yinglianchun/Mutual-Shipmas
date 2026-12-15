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

  Future<void> add() async {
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
    if (q.isEmpty) {
      focus.requestFocus();
      return;
    }
    resetField();
    focus.unfocus();
    await find(q);
  }

  String get action =>
      daily ? tr('Follow daily', '联网订阅') : tr('Search web', '联网搜索');

  Future<void> find(String q, {String provider = 'exa'}) async {
    focus.unfocus();
    final lang = RegExp(r'[\u3400-\u9fff]').hasMatch(q)
        ? 'zh'
        : RegExp('[a-zA-Z]').hasMatch(q)
        ? 'en'
        : lib.zh
        ? 'zh'
        : 'en';
    final ok = await save('world_follow', {
      'query': q,
      'provider': provider,
      'lang': lang,
      'confirmed': true,
    }, query: q);
    if (ok &&
        mounted &&
        lib
            .entries('online')
            .any(
              (j) => j['query'] == q && j['error'] == false && j['count'] > 0,
            )) {
      Navigator.pop(context, q);
    }
  }

  String service(String id) => switch (id) {
    'wikipedia' => tr('Wikipedia', '维基百科'),
    'tavily' => 'Tavily',
    _ => 'Exa',
  };

  Widget directionRow(String q) {
    final job = lib.entries('online').where((a) => a['query'] == q).firstOrNull;
    final loading = finding == q;
    final count = job?['count'] ?? 0;
    final status = loading
        ? tr('Looking for articles…', '正在查找文章…')
        : job == null
        ? daily
              ? tr('Not following', '未订阅')
              : tr('Not searched', '未搜索')
        : job['error'] == true
        ? daily
              ? tr('Failed · Retrying daily', '查找失败 · 明天自动重试')
              : tr('Search failed', '查找失败')
        : job['checkedAt'] == 0
        ? tr('Searching…', '正在查找…')
        : service(job['provider']) +
              (daily ? tr(' · Daily', ' · 每日更新') : '') +
              ' · ' +
              (count == 0
                  ? tr('No results', '暂无结果')
                  : tr('$count found', '$count 篇'));
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: busy || count == 0 ? null : () => Navigator.pop(context, q),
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
            label: Text(job == null ? action : tr('Retry', '重试')),
          )
        else if (daily)
          TextButton(
            onPressed: busy ? null : () => save('world_unfollow', {'query': q}),
            child: Text(tr('Pause', '暂停订阅')),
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
            if (action == 'find' || action == 'tavily') {
              await find(q, provider: action == 'tavily' ? 'tavily' : 'exa');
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
                      ? tr('Pause daily updates', '暂停订阅')
                      : tr('Clear web results', '清除联网结果'),
                ),
              ),
            ],
            if ((lib.state!['searchProviders'] as List?)?.contains('tavily') ==
                true)
              PopupMenuItem(
                value: 'tavily',
                child: Text(tr('Follow with Tavily', '用 Tavily 订阅')),
              ),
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
                        onPressed: busy ? null : () => Navigator.pop(context),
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
                        LayoutBuilder(
                          builder: (context, box) => Wrap(
                            children: [
                              for (final t in _topics.keys)
                                SizedBox(
                                  width:
                                      box.maxWidth /
                                      (box.maxWidth < 294 ? 2 : 3),
                                  child: _topicChip(
                                    lib.topic(t),
                                    picked.contains(t),
                                    () {
                                      if (busy) return;
                                      if (!picked.add(t)) picked.remove(t);
                                      save('world_interests', {
                                        'topics': picked.toList(),
                                      });
                                    },
                                    inset: 3,
                                  ),
                                ),
                            ],
                          ),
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
                              hintText: tr('e.g. Whale song', '比如，鲸鱼的歌声'),
                              helperText: daily
                                  ? tr(
                                      'This topic will be searched online daily.',
                                      '将联网查找这个方向的资讯，每日更新。',
                                    )
                                  : tr(
                                      'This topic will be searched online.',
                                      '将联网查找这个方向的资讯。',
                                    ),
                              helperMaxLines: 2,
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
                              suffixIcon: Padding(
                                padding: const EdgeInsets.all(5),
                                child: _WindowPress(
                                  child: FilledButton.icon(
                                    onPressed: busy ? null : add,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: ink,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      minimumSize: const Size(0, 40),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    icon: Icon(
                                      editing == null
                                          ? Icons.add_rounded
                                          : Icons.check_rounded,
                                      size: 17,
                                    ),
                                    label: Text(
                                      editing == null
                                          ? tr('Add', '添加')
                                          : tr('Save', '保存'),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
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
