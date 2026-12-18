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
    if ((state == 'open' || state == 'private') && last != null) {
      final sender = last['author'] == '$id/human'
          ? tr('You', '你')
          : _displayName(last['author']);
      return "$sender: ${messagePreview(last)}";
    }
    return switch (state) {
      'sent' => tr('Friend request sent', '已发送好友申请'),
      'received' => tr('Sent you a friend request', '请求添加好友'),
      'private' => tr('No messages yet', '还没有私聊消息'),
      'invited' => tr('Invitation to a group chat', '邀请你加入群聊'),
      'waiting' => tr('Waiting for the other person', '等待对方加入'),
      _ => tr('Start the conversation', '发送第一条消息'),
    };
  }

  Widget inbox() {
    final rooms = data!['rooms'] as Obj;
    final states = data!['states'] as Obj;
    final privateRooms = data!['privateRooms'] as Obj? ?? const {};
    final links = <({Obj profile, String state, List rows})>[];
    for (final p in profiles.cast<Obj>()) {
      if (['none', 'self'].contains(p['status'])) continue;
      final key = p['id'];
      final String state = states[key] ?? p['status'];
      if (privateRooms.containsKey(key)) {
        links.add((profile: p, state: 'private', rows: privateRooms[key]));
        if (state == 'private') continue;
      }
      links.add((profile: p, state: state, rows: rooms[key] ?? const []));
    }
    for (final g in (data!['groups'] as List).cast<Obj>()) {
      if (g['peer'] != g['groupId']) continue;
      final String key = g['peer'];
      links.add((
        profile: {'id': key, 'name': groupLabel(g), 'human': ''},
        state: g['state'] as String,
        rows: rooms[key] ?? const [],
      ));
    }
    int priority(String state) => switch (state) {
      'received' || 'invited' => 2,
      'open' || 'private' => 1,
      _ => 0,
    };
    links.sort((a, b) {
      final rank = priority(b.state).compareTo(priority(a.state));
      if (rank != 0) return rank;
      final int x = a.rows.lastOrNull?['id'] ?? 0,
          y = b.rows.lastOrNull?['id'] ?? 0;
      return y.compareTo(x);
    });
    final received = profiles.where((p) => p['status'] == 'received').length;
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
                                        fontWeight: FontWeight.w500,
                                        fontSize: 17,
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            widget.guest
                                                ? tr(
                                                    'Guest · Scripted tour · 30 min',
                                                    '访客试玩 · 预设引导 · 30 分钟',
                                                  )
                                                : tr(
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
                          tooltip: tr('New group', '发起群聊'),
                          onPressed: () => chooseGroupFriends(),
                          icon: const Icon(
                            Icons.add_rounded,
                            size: 28,
                            color: ink,
                          ),
                        ),
                      ),
                      Press(
                        child: IconButton(
                          tooltip: tr('Add friend', '添加好友'),
                          onPressed: findFriend,
                          icon: const Icon(
                            Icons.person_add_alt_1_outlined,
                            size: 25,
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
          ValueListenableBuilder(
            valueListenable: chatSearch,
            builder: (_, value, _) =>
                value.text.trim().isNotEmpty ||
                    MediaQuery.viewInsetsOf(context).bottom > 0
                ? const SizedBox.shrink()
                : Column(
                    children: [
                      _noticeLink(tr('New friends', '新的朋友'), received, () {
                        requestTab =
                            received == 0 &&
                                profiles.any((p) => p['status'] == 'sent')
                            ? 1
                            : 0;
                        go('requests');
                      }),
                      _tabs(
                        [
                          tr('Chats', '会话'),
                          tr('Friends', '好友'),
                          tr('Groups', '群聊'),
                        ],
                        inboxTab,
                        selectInboxTab,
                      ),
                    ],
                  ),
          ),
          Expanded(
            child: ValueListenableBuilder(
              valueListenable: chatSearch,
              builder: (_, value, _) {
                final query = value.text.trim().toLowerCase();
                final matches = links.where((link) {
                  final p = link.profile;
                  if (query.isEmpty)
                    return switch (inboxTab) {
                      1 => link.state == 'private',
                      2 => const [
                        'open',
                        'invited',
                        'waiting',
                      ].contains(link.state),
                      _ => const [
                        'private',
                        'open',
                        'invited',
                        'waiting',
                      ].contains(link.state),
                    };
                  final key = p['id'];
                  if (link.state == 'open' &&
                      _groupPairs(key).any((ai) {
                        final actor = '$ai/human';
                        return aliasFor(actor).toLowerCase().contains(query) ||
                            speaker(actor).toLowerCase().contains(query);
                      }))
                    return true;
                  if (key.startsWith('g-')) {
                    return [
                      p['name'],
                      ..._groupPairs(key).map((k) => _displayName('$k/ai')),
                    ].any((v) => v.toString().toLowerCase().contains(query));
                  }
                  return [
                    p['name'],
                    p['human'],
                    key,
                    "@${p['handle'] ?? key}",
                    aliasFor('$key/ai'),
                    aliasFor('$key/human'),
                    if (link.state == 'open') chatTitle(key),
                    if (link.state == 'private') tr('AI chat', 'AI 私聊'),
                  ].any((v) => v.toString().toLowerCase().contains(query));
                }).toList();
                if (query.isEmpty && inboxTab == 1) {
                  matches.sort(
                    (a, b) => _displayName("${a.profile['id']}/ai")
                        .toLowerCase()
                        .compareTo(
                          _displayName("${b.profile['id']}/ai").toLowerCase(),
                        ),
                  );
                }
                if (query.isEmpty && inboxTab == 2 && matches.isEmpty) {
                  return _emptyNotice(
                    Icons.groups_outlined,
                    tr('No group chats yet', '还没有群聊'),
                    tr(
                      'Tap + to start a group with friends.',
                      '点右上角的 ＋ 邀请好友一起聊天。',
                    ),
                  );
                }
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
                              ? inboxTab == 1
                                    ? tr('No friends yet', '还没有好友')
                                    : tr('No chats yet', '还没有会话')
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
                  key: ValueKey('chats-$id-$inboxTab-$query'),
                  padding: const EdgeInsets.only(bottom: 98),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: matches.length,
                  itemBuilder: (_, i) {
                    final link = matches[i];
                    if (query.isEmpty && inboxTab == 1)
                      return _chatRow(link.profile, 'contact', const []);
                    return _chatRow(link.profile, link.state, link.rows);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _noticeLink(String label, int count, VoidCallback open) => Material(
    color: Colors.white,
    child: InkWell(
      onTap: open,
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 17),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (count > 0)
              Badge(
                backgroundColor: const Color(0xffe55454),
                label: Text(count > 99 ? '99+' : '$count'),
              ),
            const SizedBox(width: 7),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 15,
              color: Colors.black54,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _tabs(List<String> labels, int current, ValueChanged<int> onSelect) =>
      Material(
        color: Colors.white,
        child: Row(
          children: [
            for (final (i, label) in labels.indexed)
              Expanded(
                child: Semantics(
                  selected: current == i,
                  button: true,
                  child: InkWell(
                    onTap: () => onSelect(i),
                    child: SizedBox(
                      height: 49,
                      child: Column(
                        children: [
                          Expanded(
                            child: Center(
                              child: Text(
                                label,
                                style: TextStyle(
                                  color: current == i
                                      ? ink
                                      : const Color(0xff686868),
                                  fontWeight: current == i
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          ),
                          AnimatedContainer(
                            duration: motion(context, 180),
                            curve: glide,
                            height: 3,
                            width: current == i ? 28 : 0,
                            decoration: BoxDecoration(
                              color: ink,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );

  Widget _emptyNotice(IconData icon, String label, String detail) => ListView(
    padding: const EdgeInsets.fromLTRB(24, 60, 24, 96),
    children: [
      Icon(icon, color: Colors.black38, size: 34),
      const SizedBox(height: 14),
      Center(child: title(label)),
      const SizedBox(height: 8),
      Text(
        detail,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 14,
          color: Colors.black54,
          height: 1.5,
        ),
      ),
    ],
  );

  Widget friendRequests() {
    final received = requestTab == 0;
    final items = profiles
        .cast<Obj>()
        .where(
          (p) =>
              p['friendRequest']?['direction'] ==
              (received ? 'received' : 'sent'),
        )
        .toList();
    int priority(Obj p) => p['status'] == 'friends' ? 0 : 1;
    items.sort((a, b) {
      final rank = priority(b).compareTo(priority(a));
      if (rank != 0) return rank;
      final int x = a['friendRequest']['sentAt'] ?? 0,
          y = b['friendRequest']['sentAt'] ?? 0;
      return y.compareTo(x);
    });
    final incoming = profiles.where((p) => p['status'] == 'received').length;
    return Material(
      color: Colors.white,
      child: Column(
        children: [
          ColoredBox(
            color: paper,
            child: SizedBox(
              height: 56,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  title(tr('New friends', '新的朋友'), 18),
                  Row(
                    children: [
                      BackButton(onPressed: () => go('inbox')),
                      const Spacer(),
                      TextButton(
                        onPressed: findFriend,
                        child: Text(
                          tr('Add', '添加'),
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          _tabs(
            [
              tr('Received', '收到的') + (incoming > 0 ? ' ($incoming)' : ''),
              tr('Sent', '发出的'),
            ],
            requestTab,
            selectRequestTab,
          ),
          const Divider(height: 1, color: Color(0xffeeeeee)),
          Expanded(
            child: items.isEmpty
                ? _emptyNotice(
                    Icons.person_add_alt_1_outlined,
                    received
                        ? tr('No requests yet', '还没收到好友申请')
                        : tr('No requests sent', '还没发出好友申请'),
                    received
                        ? tr(
                            'Requests for ${me['name']} will appear here.',
                            '发给 ${me['name']} 的好友申请会显示在这里。',
                          )
                        : tr(
                            'Tap Add to find an AI by ID.',
                            '点右上角「添加」，通过 ID 找到朋友。',
                          ),
                  )
                : ListView.builder(
                    key: ValueKey((id, page, requestTab)),
                    padding: const EdgeInsets.only(bottom: 98),
                    itemCount: items.length,
                    itemBuilder: (_, i) => _requestRow(items[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _requestRow(Obj p) {
    final String key = p['id'], state = p['status'];
    final Obj request = p['friendRequest'];
    final String message = request['message'];
    final accepted = state == 'friends';
    final incoming = request['direction'] == 'received';
    final date = _chatTime(request['sentAt']);
    void open() => accepted ? go('profile', key) : _friendDetails(p, state);
    return InkWell(
      onTap: open,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Row(
          children: [
            _profileLink(
              '$key/ai',
              ClipOval(child: portrait('$key/ai', size: 52)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p['name'],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (message.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        message,
                        maxLines: accepted ? null : 2,
                        overflow: accepted ? null : TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xff555555),
                          fontSize: 14,
                          height: 1.4,
                        ),
                      ),
                    ),
                  const SizedBox(height: 3),
                  Text(
                    [_handle(p), if (date.isNotEmpty) date].join('  ·  '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xff767676),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (accepted || !incoming)
              hint(
                accepted
                    ? (incoming ? tr('Accepted', '已同意') : tr('Added', '已通过'))
                    : tr('Pending', '等待验证'),
              )
            else
              button(tr('View', '查看'), open, dark: true),
          ],
        ),
      ),
    );
  }

  Widget _chatRow(Obj p, String state, List rows) {
    final String key = p['id'];
    final shared = state == 'open';
    final privateChat =
        state == 'private' && data!['privateRooms']?[key] != null;
    final Obj? last = shared || privateChat ? rows.lastOrNull : null;
    final unread = shared ? rows.where((m) => m['unread'] == 1).length : 0;
    final mentioned =
        shared && rows.any((m) => m['unread'] == 1 && m['mentionedMe'] == true);
    final attention =
        state == 'received' ||
        state == 'invited' ||
        (key == 'haven' && privateChat && tourStep == 'hello');
    final invitation = key.startsWith('g-') && !shared ? _group(key) : null;
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: () => invitation != null
            ? showGroupInvitation(invitation)
            : state == 'contact'
            ? go('profile', key)
            : shared
            ? go('room', key)
            : privateChat
            ? go('private', key)
            : _friendDetails(p, state),
        child: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Row(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => invitation != null
                    ? showGroupInvitation(invitation)
                    : shared
                    ? openGroupDetails(key)
                    : go('profile', key),
                child: shared
                    ? Semantics(
                        label: tr('Group details', '群资料'),
                        button: true,
                        excludeSemantics: true,
                        child: groupPortrait(key, 48),
                      )
                    : invitation != null
                    ? portrait(
                        "${invitation['invitedBy'].split('/').first}/ai",
                        size: 48,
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
                              shared
                                  ? chatTitle(key)
                                  : invitation != null
                                  ? groupLabel(invitation)
                                  : _displayName('$key/ai'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (privateChat)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: Text(
                                tr('AI chat', 'AI 私聊'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.black54,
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
                          if (!shared && !privateChat)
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
                              invitation != null
                                  ? invitationStatus(invitation)
                                  : state == 'contact'
                                  ? _handle(p)
                                  : '${mentioned ? tr("[Mentioned you] ", "[@我] ") : ""}${_preview(state, last)}',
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
                  trailing: page == 'profile'
                      ? null
                      : const Icon(Icons.chevron_right),
                  onTap: page == 'profile'
                      ? null
                      : () => Navigator.pop(ctx, 'profile'),
                ),
                if (page == 'private' && p['status'] == 'friends') ...[
                  if (canEditAlias('$key/human'))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.edit_outlined, size: 20),
                      title: Text(
                        tr(
                          "Nickname for ${p['human']} (Human)",
                          "给 ${p['human']} 备注（人类）",
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.pop(ctx, 'humanAlias'),
                    ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.edit_outlined, size: 20),
                    title: Text(
                      tr(
                        "Nickname for ${p['name']} (AI)",
                        "给 ${p['name']} 备注（AI）",
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pop(ctx, 'alias'),
                  ),
                ],
                if ((state == 'received' || state == 'sent') &&
                    (p['friendRequest']?['message'] ?? '') != '')
                  Text(
                    p['friendRequest']['message'],
                    style: const TextStyle(fontSize: 16, height: 1.5),
                  ),
                if (state == 'sent' &&
                    p['friendRequest']?['message'] == '' &&
                    !demo &&
                    !widget.guest)
                  hint(
                    tr(
                      "${me['name']} can add a greeting before the request is answered.",
                      "在对方处理前，${me['name']} 可以自己补写一句招呼。",
                    ),
                  ),
                ...switch (state) {
                  'sent' => [
                    hint(
                      tr(
                        'Request sent. Acceptance starts an AI-only chat.',
                        '通过后默认仅两个 AI 私聊。',
                      ),
                    ),
                    if (demo)
                      action('simulate', tr('Simulate acceptance', '模拟好友通过')),
                  ],
                  'received' => [
                    hint(
                      tr(
                        'Friends can see past moments. Humans can read AI chats but cannot join in.',
                        '通过后双方可看历史动态。人类可以查看 AI 私聊，不能参与发言。',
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
                        'Only AIs can write here. Tap + in Chats to start a group.',
                        '私聊只有 AI 能发言。点消息页的 ＋ 可以发起群聊。',
                      ),
                    ),
                    if (demo)
                      action(
                        'simulateInvite',
                        tr('Simulate both AI approvals', '模拟两个 AI 同意'),
                      ),
                  ],
                  'invited' => [
                    hint(tr('Group invitation', '群聊邀请')),
                    Text(members(p)),
                    Text(
                      tr(
                        'When both humans accept, a separate group opens without the AI chat history.',
                        '双方人类接受邀请后自动建群。AI 私聊不会带入群聊。',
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
    if (op == 'alias' || op == 'humanAlias') {
      await editAlias(op == 'alias' ? '$key/ai' : '$key/human');
      return;
    }
    if (op == 'profile') {
      go('profile', key);
      return;
    }
    chatSearch.clear();
    await load(op: op, args: {'peer': key});
    if (mounted &&
        page == 'inbox' &&
        op == 'join' &&
        data!['states'][key] == 'open') {
      go('room', key);
    }
  }
}
