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
            color:
                colors[(profiles.indexOf(person(key)) * 2 + (ai ? 1 : 0)) %
                    colors.length],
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
      topStart: Radius.circular(first ? 21 : 6),
      bottomStart: Radius.circular(last ? 21 : 6),
      topEnd: const Radius.circular(21),
      bottomEnd: const Radius.circular(21),
    ).resolve(mine ? TextDirection.rtl : TextDirection.ltr);
    final sent = m['sentAt'];
    final date = sent == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(sent);
    final time = date == null
        ? ''
        : '${date.hour}:${date.minute.toString().padLeft(2, "0")}';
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
                    child: AnimatedContainer(
                      duration: motion(context, 155),
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: corners,
                        border: Border.all(color: const Color(0x0b000000)),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text.rich(
                            TextSpan(
                              style: const TextStyle(
                                fontFamily: 'DM',
                                fontSize: 15,
                                height: 1.35,
                                color: ink,
                              ),
                              children: [
                                TextSpan(text: m['body']),
                                if (time.isNotEmpty)
                                  TextSpan(
                                    text: '  $time',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xff535862),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          AnimatedSize(
                            duration: motion(context, 160),
                            curve: glide,
                            child: expanded
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      [
                                        if (date != null)
                                          '${date.year}/${date.month}/${date.day}'
                                        else
                                          tr('Time unavailable', '时间未知'),
                                        if (mine) receipt,
                                      ].join(' · '),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.black54,
                                      ),
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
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
