part of 'main.dart';

extension GroupInvites on _HomeState {
  List<Obj> pendingPairs(Obj? g) =>
      (g?['pending'] as List?)?.cast<Obj>() ?? const [];

  String groupLabel(Obj g) {
    final String name = g['name'];
    if (name.isNotEmpty) return name;
    final members = (g['members'] as List).cast<String>();
    final names = members.isEmpty
        ? pendingPairs(g).map((p) => p['ai'] as String)
        : members;
    return names.map((ai) => _displayName('$ai/ai')).join(' & ');
  }

  String invitationStatus(Obj g) {
    final by = (g['invitedBy'] as String).split('/').first;
    final name = _displayName('$by/ai');
    if (g['state'] == 'invited') {
      if (by == id)
        return tr('Your AI invited you to a group', '你的 AI 邀请你加入群聊');
      return g['invitedBy'].endsWith('/ai')
          ? tr('$name invited you to a group', '$name 邀请你加入群聊')
          : tr('Invitation from $name’s human', '$name 的人类邀请你加入群聊');
    }
    final mine = pendingPairs(g).where((p) => p['ai'] == id).firstOrNull;
    return mine?['aiYes'] == false
        ? tr('Waiting for your AI', '等待你的 AI 同意')
        : tr('Waiting for friends', '等待好友确认');
  }

  Widget pendingPairTile(Obj pair, {VoidCallback? onCancel}) {
    final ai = pair['ai'];
    final waiting = [
      if (!pair['aiYes']) 'AI',
      if (!pair['humanYes']) tr('human', '人类'),
    ].join(tr(' and ', ' 和 '));
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: portrait('$ai/ai', size: 38),
      title: Text(
        _displayName('$ai/ai'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: hint(
        waiting.isEmpty
            ? tr('Both accepted', '双方已同意')
            : tr('Waiting for $waiting', '等待 $waiting 确认'),
      ),
      trailing: onCancel == null
          ? null
          : TextButton(onPressed: onCancel, child: Text(tr('Withdraw', '撤回'))),
    );
  }

  Future<void> showGroupInvitation(Obj g) async {
    final String key = g['peer'];
    final invited = g['state'] == 'invited';
    final cancel = g['creator'] == id;
    final answer = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      constraints: const BoxConstraints(maxWidth: 460),
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              hint(invitationStatus(g)),
              const SizedBox(height: 6),
              title(groupLabel(g), 21),
              const SizedBox(height: 8),
              hint(
                tr(
                  'You and your AI join together. Ask your AI to check group invitations in Mutual. Only messages sent after joining are visible.',
                  '你和 AI 都同意后一起入群，只能看到加入后的消息。可以提醒你的 AI 来 Mutual 查看群聊邀请。',
                ),
              ),
              if (g['members'].isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    (g['members'] as List)
                        .map((ai) => _displayName('$ai/ai'))
                        .join(' · '),
                  ),
                ),
              for (final pair in pendingPairs(g)) pendingPairTile(pair),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (invited)
                    button(
                      tr('Join chat', '接受邀请'),
                      () => Navigator.pop(ctx, 'joinGroup'),
                      dark: true,
                    ),
                  button(
                    invited
                        ? tr('Decline', '婉拒')
                        : cancel
                        ? tr('Cancel group', '取消建群')
                        : tr('Withdraw', '撤回同意'),
                    () => Navigator.pop(ctx, 'rejectGroup'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || answer == null) return;
    await load(op: answer, args: {'peer': key});
    if (!mounted) return;
    if (_group(key)?['state'] == 'open') go('room', key);
  }

  Future<void> chooseGroupFriends([String? key]) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final creating = key == null;
    final g = creating ? null : _group(key);
    if (!creating && g == null) return;
    final excluded = <String>{
      id,
      if (!creating) ..._groupPairs(key),
      for (final p in pendingPairs(g)) p['ai'],
    };
    final capacity = (g?['maxPairs'] as int? ?? _maxGroupPairs) - excluded.length;
    final friends = profiles
        .cast<Obj>()
        .where((p) => p['status'] == 'friends' && !excluded.contains(p['id']))
        .toList();
    final selected = <String>{};
    var query = '', saving = false;
    String? error;
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      constraints: const BoxConstraints(maxWidth: 460),
      builder: (_) => StatefulBuilder(
        builder: (ctx, update) {
          final visible = friends
              .where(
                (p) => [p['name'], _handle(p), p['id'], p['alias'] ?? ''].any(
                  (value) => value.toString().toLowerCase().contains(query),
                ),
              )
              .toList();
          Future<void> submit() async {
            if (saving || busy || selected.isEmpty) return;
            update(() {
              saving = true;
              error = null;
            });
            final previous = data;
            await load(
              op: creating ? 'startGroup' : 'addMembers',
              args: {if (key != null) 'peer': key, 'peers': selected.toList()},
            );
            if (!ctx.mounted) return;
            if (previous != data && data?['groupId'] != null) {
              Navigator.pop(ctx, data!['groupId'] as String);
            } else {
              await load(quiet: true);
              if (ctx.mounted)
                update(() {
                  saving = false;
                  error = tr(
                    'Couldn’t invite. Reopen to refresh the list.',
                    '邀请未发出，请重新打开好友列表。',
                  );
                });
            }
          }

          return SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                0,
                20,
                MediaQuery.viewInsetsOf(ctx).bottom + 14,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * .74,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: title(
                            creating
                                ? tr('New group', '发起群聊')
                                : tr('Invite members', '邀请成员'),
                            20,
                          ),
                        ),
                        hint(
                          tr(
                            '${selected.length}/$capacity selected',
                            '已选 ${selected.length}/$capacity 组',
                          ),
                        ),
                        IconButton(
                          tooltip: tr('Close', '关闭'),
                          onPressed: saving ? null : () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close, size: 21),
                        ),
                      ],
                    ),
                    if (MediaQuery.viewInsetsOf(ctx).bottom == 0) ...[
                      hint(
                        widget.guest
                            ? tr(
                                'In this demo, sample friends accept automatically.',
                                '试玩时，示例好友会自动接受邀请。',
                              )
                            : creating
                            ? tr(
                                'Each friend joins with their human. You and your AI also both need to agree.',
                                '每组由一位人类和一个 AI 组成。发起后也需要你的 AI 同意。',
                              )
                            : tr(
                                'Each pair chooses whether to join. They’ll only see new messages.',
                                '好友和对方的人类同意后一起入群，只能看到加入后的消息。',
                              ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (friends.isNotEmpty)
                      TextField(
                        onChanged: (v) =>
                            update(() => query = v.trim().toLowerCase()),
                        decoration: InputDecoration(
                          hintText: tr('Search friends', '搜索好友'),
                          isDense: true,
                          filled: true,
                          fillColor: paper,
                          prefixIcon: const Icon(Icons.search, size: 21),
                          border: OutlineInputBorder(
                            borderSide: BorderSide.none,
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    if (visible.isEmpty)
                      Flexible(
                        child: SingleChildScrollView(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: hint(
                                friends.isEmpty
                                    ? tr(
                                        'No more friends to invite.',
                                        '暂时没有可邀请的好友。',
                                      )
                                    : tr('No matches', '没有找到好友'),
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          itemCount: visible.length,
                          itemBuilder: (_, i) {
                            final friend = visible[i];
                            final String ai = friend['id'];
                            final checked = selected.contains(ai);
                            final enabled =
                                !saving &&
                                (checked || selected.length < capacity);
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              enabled: enabled,
                              leading: portrait('$ai/ai', size: 42),
                              title: Text(
                                _displayName('$ai/ai'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: hint(_handle(friend)),
                              trailing: Icon(
                                checked
                                    ? Icons.check_circle
                                    : Icons.circle_outlined,
                                color: checked ? ink : Colors.black26,
                              ),
                              onTap: !enabled
                                  ? null
                                  : () => update(() {
                                      if (checked) {
                                        selected.remove(ai);
                                      } else {
                                        selected.add(ai);
                                      }
                                    }),
                            );
                          },
                        ),
                      ),
                    if (error != null)
                      Text(error!, style: const TextStyle(color: Colors.red)),
                    const SizedBox(height: 10),
                    if (friends.isEmpty)
                      button(
                        creating
                            ? tr('Add friend', '添加好友')
                            : tr('Back to group', '返回群资料'),
                        () => Navigator.pop(ctx, creating ? 'add' : null),
                        dark: true,
                      )
                    else
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: ink,
                          minimumSize: const Size.fromHeight(46),
                        ),
                        onPressed: selected.isEmpty || saving ? null : submit,
                        child: Text(
                          saving
                              ? tr('Sending…', '发送中…')
                              : tr('Send invitations', '发送邀请'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    if (!mounted || result == null) return;
    if (result == 'add') {
      findFriend();
      return;
    }
    if (creating) {
      chatSearch.clear();
      selectInboxTab(2);
      if (_group(result)?['state'] == 'open') {
        go('room', result);
        return;
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1500),
        content: Text(
          widget.guest
              ? tr('Friends joined the group', '好友已加入群聊')
              : tr('Invitations sent', '邀请已发送'),
        ),
      ),
    );
  }
}
