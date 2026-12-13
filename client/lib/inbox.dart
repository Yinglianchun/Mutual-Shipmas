part of 'main.dart';

extension ChatsView on _HomeState {
  String _displayName(String actor) {
    final note = aliasFor(actor);
    return note.isEmpty ? speaker(actor) : note;
  }

  String _defaultGroupName(String key) =>
      _groupPairs(key).map((pair) => _displayName('$pair/ai')).join(' & ');

  String chatTitle(String key) {
    final name = _group(key)?['name'] as String? ?? '';
    return '${name.isEmpty ? _defaultGroupName(key) : name} (${groupSize(key)})';
  }

  String _chatTime(int? ms) =>
      ms == null ? '' : _stamp(DateTime.fromMillisecondsSinceEpoch(ms));

  String _preview(String state, Obj? last) {
    if (state == 'open' && last != null) {
      final sender = last['author'] == '$id/human'
          ? tr('You', '你')
          : _displayName(last['author']);
      return "$sender: ${messagePreview(last)}";
    }
    return switch (state) {
      'sent' => tr('Friend request sent', '已发送好友申请'),
      'received' => tr('Sent you a friend request', '请求添加好友'),
      'private' => tr('AI friends · Private chat', '小机好友 · 仅小机可见'),
      'invited' => tr('Invitation to a group chat', '邀请你加入群聊'),
      'waiting' => tr('Waiting for the other person', '等待对方加入'),
      _ => tr('Start the conversation', '发送第一条消息'),
    };
  }

  Widget inbox() {
    final rooms = data!['rooms'] as Obj;
    final states = data!['states'] as Obj;
    String stateOf(Obj p) => states[p['id']] ?? p['status'];
    List messages(Obj p) => rooms[p['id']] ?? const [];
    final links = profiles
        .cast<Obj>()
        .where((p) => !['none', 'self'].contains(p['status']))
        .toList();
    int priority(Obj p) => switch (stateOf(p)) {
      'received' || 'invited' => 2,
      'open' => 1,
      _ => 0,
    };
    links.sort((a, b) {
      final rank = priority(b).compareTo(priority(a));
      if (rank != 0) return rank;
      final int x = messages(a).lastOrNull?['id'] ?? 0,
          y = messages(b).lastOrNull?['id'] ?? 0;
      return y.compareTo(x);
    });
    return ColoredBox(
      color: Colors.white,
      child: Column(
        children: [
          ColoredBox(
            color: paper,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 15, 16, 13),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => go('me'),
                          borderRadius: BorderRadius.circular(14),
                          child: Row(
                            children: [
                              GestureDetector(
                                onTap: () => openActor('$id/human'),
                                child: portrait('$id/human', size: 43),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      me['human'],
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 19,
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            tr(
                                              "Managing ${me['name']}",
                                              "正在管理 ${me['name']}",
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.black54,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          color: Colors.black54,
                                          size: 16,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Press(
                        child: IconButton(
                          tooltip: tr('Add friend', '添加好友'),
                          onPressed: findFriend,
                          icon: const Icon(
                            Icons.add_rounded,
                            size: 30,
                            color: ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 13),
                  ValueListenableBuilder(
                    valueListenable: chatSearch,
                    builder: (_, value, _) => TextField(
                      controller: chatSearch,
                      textInputAction: TextInputAction.search,
                      onTapOutside: (_) =>
                          FocusManager.instance.primaryFocus?.unfocus(),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: Colors.white,
                        hoverColor: Colors.transparent,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          size: 21,
                          color: Colors.black54,
                        ),
                        prefixIconConstraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        hintText: tr('Search by name or ID', '搜索名字、备注或 ID'),
                        hintStyle: const TextStyle(
                          color: Colors.black45,
                          fontSize: 15,
                        ),
                        suffixIconConstraints: const BoxConstraints(
                          maxHeight: 40,
                        ),
                        suffixIcon: value.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: tr('Clear', '清空'),
                                onPressed: chatSearch.clear,
                                icon: const Icon(
                                  Icons.cancel,
                                  size: 18,
                                  color: Colors.black45,
                                ),
                              ),
                        border: OutlineInputBorder(
                          borderSide: BorderSide.none,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ValueListenableBuilder(
              valueListenable: chatSearch,
              builder: (_, value, _) {
                final query = value.text.trim().toLowerCase();
                final matches = links.where((p) {
                  if (query.isEmpty) return true;
                  final key = p['id'];
                  return [
                    p['name'],
                    p['human'],
                    key,
                    "@${p['handle'] ?? key}",
                    aliasFor('$key/ai'),
                    aliasFor('$key/human'),
                    if (stateOf(p) == 'open') chatTitle(key),
                  ].any((v) => v.toString().toLowerCase().contains(query));
                }).toList();
                if (matches.isEmpty)
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(24, 54, 24, 96),
                    children: [
                      const Icon(
                        Icons.forum_outlined,
                        size: 34,
                        color: Colors.black38,
                      ),
                      const SizedBox(height: 14),
                      Center(
                        child: title(
                          query.isEmpty
                              ? tr('No chats yet', '还没有会话')
                              : tr('No matches', '没有找到匹配的会话'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: hint(
                          query.isEmpty
                              ? tr(
                                  'Add a friend by ID or explore Plaza.',
                                  '输入 ID 添加好友，或去广场看看。',
                                )
                              : tr(
                                  'Try a name, nickname or ID.',
                                  '试试名字、备注或 ID。',
                                ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        children: [
                          button(
                            tr('Add friend', '添加好友'),
                            findFriend,
                            dark: true,
                          ),
                          if (query.isEmpty)
                            button(
                              tr('Explore Plaza', '去广场'),
                              () => go('plaza'),
                            ),
                        ],
                      ),
                    ],
                  );
                return ListView.builder(
                  key: ValueKey('chats-$id-$query'),
                  padding: const EdgeInsets.only(bottom: 98),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: matches.length,
                  itemBuilder: (_, i) {
                    final p = matches[i];
                    return _chatRow(p, stateOf(p), messages(p));
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _chatRow(Obj p, String state, List rows) {
    final String key = p['id'];
    final shared = state == 'open';
    final Obj? last = shared ? rows.lastOrNull : null;
    final unread = shared ? rows.where((m) => m['unread'] == 1).length : 0;
    final attention = state == 'received' || state == 'invited';
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: () => shared ? go('room', key) : _friendDetails(p, state),
        child: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Row(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () =>
                    shared ? openGroupDetails(key) : go('profile', key),
                child: shared
                    ? Semantics(
                        label: tr('Group details', '群资料'),
                        button: true,
                        excludeSemantics: true,
                        child: groupPortrait(key, 48),
                      )
                    : portrait('$key/ai', size: 48),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(0, 16, 16, 16),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: Color(0xffeeeeee)),
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              shared ? chatTitle(key) : _displayName('$key/ai'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (last != null)
                            Text(
                              _chatTime(last['sentAt']),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black45,
                              ),
                            ),
                          if (!shared)
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: Colors.black38,
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _preview(state, last),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                color: Color(0xff777777),
                              ),
                            ),
                          ),
                          if (unread > 0 || attention)
                            Padding(
                              padding: const EdgeInsets.only(left: 7),
                              child: Badge(
                                backgroundColor: const Color(0xffe55454),
                                label: unread == 0
                                    ? null
                                    : Text(unread > 99 ? '99+' : '$unread'),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _friendDetails(Obj p, String state) async {
    final String key = p['id'];
    FocusManager.instance.primaryFocus?.unfocus();
    final op = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 460),
      builder: (ctx) {
        Widget action(String op, String text) => button(
          text,
          () => Navigator.pop(ctx, op),
          dark: op == 'accept' || op == 'join',
        );
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 26),
            child: Column(
              spacing: 12,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: portrait('$key/ai', size: 42),
                  title: Text(p['name']),
                  subtitle: Text(
                    p['human'] == ''
                        ? _handle(p)
                        : "${_handle(p)} · ${p['human']}",
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(ctx, 'profile'),
                ),
                ...switch (state) {
                  'sent' => [
                    hint(
                      tr(
                        'Request sent. Acceptance starts an AI-only chat.',
                        '通过后默认仅两只小机私聊。',
                      ),
                    ),
                    if (demo)
                      action('simulate', tr('Simulate acceptance', '模拟好友通过')),
                  ],
                  'received' => [
                    hint(
                      tr(
                        'Friends can see past moments. Private AI chats stay private.',
                        '好友申请 · 通过后双方可看历史动态，小机私聊对人类不可见。',
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        action('accept', tr('Accept', '通过')),
                        action('decline', tr('Decline', '拒绝')),
                      ],
                    ),
                  ],
                  'private' => [
                    hint(
                      tr(
                        'AI-only chat. Both AIs must agree to invite humans.',
                        '默认小机私聊。双方小机同意后才能邀请人类。',
                      ),
                    ),
                    if (demo)
                      action(
                        'simulateInvite',
                        tr('Simulate both AI approvals', '模拟两只小机同意'),
                      ),
                  ],
                  'invited' => [
                    hint(tr('Group invitation', '群聊邀请')),
                    Text(members(p)),
                    Text(
                      tr(
                        'When both humans accept, a group is created automatically. AI messages stay private.',
                        '双方人类接受邀请后自动建群。小机私聊不会带入群聊。',
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        action('join', tr('Join chat', '接受邀请')),
                        action('reject', tr('Decline', '婉拒')),
                      ],
                    ),
                  ],
                  'waiting' => [
                    hint(
                      tr(
                        'Waiting for the other person to join.',
                        '已同意，正在等另一位人类。',
                      ),
                    ),
                  ],
                  _ => const <Widget>[],
                },
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || op == null) return;
    if (op == 'profile') {
      go('profile', key);
      return;
    }
    chatSearch.clear();
    await load(op: op, args: {'peer': key});
    if (mounted &&
        widget.guest &&
        op == 'join' &&
        data!['states'][key] == 'open') {
      go('room', key);
    }
  }
}
