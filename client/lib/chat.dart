part of 'main.dart';

extension Conversation on _HomeState {
  String speaker(String actor) {
    final parts = actor.split('/');
    return person(parts.first)[parts.last == 'ai' ? 'name' : 'human'];
  }

  String aliasFor(String actor) =>
      web.window.localStorage.getItem('mutual.note.$id.$actor') ?? '';
  Future<void> editAlias(String actor) async {
    var value = aliasFor(actor);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${tr("Nickname", "备注")} · ${speaker(actor)}'),
        content: TextFormField(
          initialValue: value,
          autofocus: true,
          maxLength: 24,
          onChanged: (v) => value = v,
          decoration: InputDecoration(
            hintText: tr('Only visible to you', '仅自己可见'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('Cancel', '取消')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, value.trim()),
            child: Text(tr('Save', '保存')),
          ),
        ],
      ),
    );
    if (result != null && mounted) {
      web.window.localStorage.setItem('mutual.note.$id.$actor', result);
      refreshChat();
    }
  }

  Widget avatar(String actor) {
    final ai = actor.endsWith('/ai');
    final key = actor.split('/').first;
    final colors = const [
      Color(0xff41546c),
      Color(0xff6b6444),
      Color(0xff764b56),
      Color(0xff47675a),
      Color(0xff635477),
      Color(0xff87563d),
    ];
    return Tooltip(
      message: tr('Edit nickname', '修改备注'),
      child: GestureDetector(
        onTap: () => editAlias(actor),
        child: Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors[profiles.indexOf(person(key)) * 2 + (ai ? 1 : 0)],
            borderRadius: BorderRadius.circular(ai ? 11 : 18),
          ),
          child: Text(
            speaker(actor)[0],
            style: const TextStyle(
              fontFamily: 'DM',
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget messageLine(List messages, int i) {
    final m = messages[i], actor = m['author'] as String;
    final mine = actor == '$id/human';
    final first = i == 0 || messages[i - 1]['author'] != actor;
    final last = i == messages.length - 1 || messages[i + 1]['author'] != actor;
    final name = speaker(actor), note = aliasFor(actor);
    final color = mine ? _HomeState.tones[themeIndex] : Colors.white;
    final corners = BorderRadiusDirectional.only(
      topStart: Radius.circular(first ? 9 : 6),
      bottomStart: Radius.circular(last ? 17 : 6),
      topEnd: const Radius.circular(17),
      bottomEnd: const Radius.circular(17),
    ).resolve(mine ? TextDirection.rtl : TextDirection.ltr);
    final sent = m['sentAt'];
    final time = sent == null
        ? tr('Time unavailable', '时间未知')
        : TimeOfDay.fromDateTime(
            DateTime.fromMillisecondsSinceEpoch(sent),
          ).format(context);
    final count = m['readers'] ?? 0;
    final receipt = count == 0
        ? tr('Sent', '已发送')
        : tr('Read by $count of 3', '$count/3 已读');
    final expanded = shownMessage == m['id'];
    return Bubble(
      key: ValueKey(m['id']),
      mine: mine,
      fresh: m['id'] > lastSeen,
      child: Padding(
        padding: EdgeInsets.only(top: first ? 16 : 3),
        child: Row(
          textDirection: mine ? TextDirection.rtl : TextDirection.ltr,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            first ? avatar(actor) : const SizedBox(width: 34),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: mine
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  if (first)
                    GestureDetector(
                      onTap: () => editAlias(actor),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Text(
                          '${note.isEmpty ? name : "$note · $name"}  ·  ${actor.endsWith("/ai") ? "AI" : tr("Human", "人类")}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xff565656),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  GestureDetector(
                    onTap: () => toggleMessage(m['id']),
                    onLongPress: () => toggleMessage(m['id']),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        if (first)
                          Positioned(
                            top: 5,
                            left: mine ? null : -4,
                            right: mine ? -4 : null,
                            child: Transform.rotate(
                              angle: .7854,
                              child: Container(
                                width: 11,
                                height: 11,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(2),
                                  color: color,
                                ),
                              ),
                            ),
                          ),
                        AnimatedContainer(
                          duration: motion(context, 155),
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: corners,
                          ),
                          padding: const EdgeInsets.fromLTRB(13, 9, 13, 9),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Padding(
                                padding: EdgeInsets.only(
                                  right: mine && !expanded ? 16 : 0,
                                ),
                                child: Text(
                                  m['body'],
                                  style: const TextStyle(
                                    fontSize: 15,
                                    height: 1.38,
                                  ),
                                ),
                              ),
                              AnimatedSize(
                                duration: motion(context, 170),
                                curve: glide,
                                child: expanded
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(
                                          mine ? '$time · $receipt' : time,
                                          style: const TextStyle(
                                            fontFamily: 'DM',
                                            color: Colors.black54,
                                            fontSize: 11,
                                          ),
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                        ),
                        if (mine && !expanded)
                          Positioned(
                            bottom: 7,
                            right: 7,
                            child: Icon(
                              count > 0
                                  ? _HomeState.symbols[themeIndex].$2
                                  : _HomeState.symbols[themeIndex].$1,
                              size: 13,
                              color: Colors.black45,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 22),
          ],
        ),
      ),
    );
  }
}
