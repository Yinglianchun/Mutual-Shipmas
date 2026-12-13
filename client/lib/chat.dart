part of 'main.dart';

extension Conversation on _HomeState {
  String speaker(String actor) {
    final parts = actor.split('/');
    return person(parts.first)[parts.last == 'ai' ? 'name' : 'human'];
  }

  Color portraitColor(String key, bool ai) {
    const colors = [
      Color(0xff41546c),
      Color(0xff6b6444),
      Color(0xff764b56),
      Color(0xff47675a),
      Color(0xff635477),
      Color(0xff87563d),
    ];
    final base = !ai && (data!['managed'] as List?)?.contains(key) == true
        ? data!['managed'].first as String
        : key;
    return colors[(profiles.indexOf(person(base)) * 2 + (ai ? 1 : 0)) %
        colors.length];
  }

  Widget portrait(String actor, {double size = 34}) {
    final ai = actor.endsWith('/ai');
    final key = actor.split('/').first;
    final profile = person(key);
    return _Portrait(
      name: speaker(actor),
      ai: ai,
      size: size,
      color: portraitColor(key, ai),
      photo: profile[ai ? 'avatar' : 'humanAvatar'],
    );
  }

  Widget _profileLink(String actor, Widget child) => MouseRegion(
    cursor: SystemMouseCursors.click,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => openActor(actor),
      child: child,
    ),
  );

  Widget avatar(String actor) => Semantics(
    button: true,
    label: '${tr("View profile", "查看主页")} · ${speaker(actor)}',
    child: _profileLink(actor, portrait(actor)),
  );

  DateTime? _sent(Obj message) {
    final ms = message['sentAt'] as int?;
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  String _stamp(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    final time = '${two(date.hour)}:${two(date.minute)}';
    final now = DateTime.now();
    if (DateUtils.isSameDay(date, now)) return time;
    final year = date.year == now.year ? '' : '${date.year}/';
    return '$year${two(date.month)}/${two(date.day)} $time';
  }

  bool _separate(DateTime? left, DateTime? right) =>
      left == null || right == null
      ? left != right
      : !DateUtils.isSameDay(left, right) ||
            right.difference(left).inMinutes.abs() >= 5;

  Widget _chatPhoto(String url, {bool small = false}) => MouseRegion(
    cursor: SystemMouseCursors.zoomIn,
    child: GestureDetector(
      onTap: () => showPhoto(url),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(small ? 6 : 13),
        child: Image(
          image: _photoSource(url),
          width: small ? 42 : 212,
          height: small ? 42 : 155,
          fit: BoxFit.cover,
          semanticLabel: tr('View image', '查看图片'),
          errorBuilder: (_, _, _) => const Padding(
            padding: EdgeInsets.all(8),
            child: Icon(Icons.broken_image_outlined, color: Colors.black45),
          ),
        ),
      ),
    ),
  );

  Widget _chatFile(Obj file) {
    final bytes = file['size'] as int;
    final size = bytes < 1024
        ? '$bytes B'
        : bytes < 1024 * 1024
        ? '${(bytes / 1024).toStringAsFixed(1)} KB'
        : '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => downloadAttachment(file),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.description_outlined, size: 28),
              const SizedBox(width: 9),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      file['name'],
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      size,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Icon(
                Icons.file_download_outlined,
                size: 19,
                semanticLabel: tr('Download', '下载'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quotedMessage(Obj quote) {
    final actor = quote['author'] as String;
    final sent = _sent(quote);
    final image = quote['image'] as String?;
    final file = quote['attachment'] as Obj?;
    final body = quote['body'] as String? ?? '';
    final caption = [
      if (file != null) file['name'],
      if (body.isNotEmpty) body,
    ].join(' · ');
    return Container(
      width: 228,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0x0e000000),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: [
          if (image != null) ...[
            _chatPhoto(image, small: true),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        _displayName(actor),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (sent != null)
                      Text(
                        '  ${_stamp(sent)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.black54,
                        ),
                      ),
                  ],
                ),
                if (caption.isNotEmpty)
                  Text(
                    caption,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: Color(0xff54565a),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget messageLine(List messages, int i) {
    final m = messages[i] as Obj;
    final actor = m['author'] as String, mid = m['id'] as int;
    final mine = actor == '$id/human';
    final sent = _sent(m);
    final group = i == 0 || _separate(_sent(messages[i - 1]), sent);
    final first = group || messages[i - 1]['author'] != actor;
    final last =
        i == messages.length - 1 ||
        messages[i + 1]['author'] != actor ||
        _separate(sent, _sent(messages[i + 1]));
    final name = speaker(actor), note = aliasFor(actor);
    final color = mine ? _HomeState.tones[themeIndex] : Colors.white;
    final corners = BorderRadiusDirectional.only(
      topStart: Radius.circular(first ? 16 : 6),
      bottomStart: Radius.circular(last ? 20 : 6),
      topEnd: const Radius.circular(20),
      bottomEnd: const Radius.circular(20),
    ).resolve(mine ? TextDirection.rtl : TextDirection.ltr);
    final count = m['readers'] ?? 0;
    final receipt = count == 0
        ? tr('Sent', '已发送')
        : tr('Read by $count of 3', '$count/3 已读');
    final expanded = shownMessage == mid;
    final body = m['body'] as String? ?? '';
    final quote = m['replyTo'] as Obj?;
    final image = m['image'] as String?;
    final file = m['attachment'] as Obj?;
    final parts = [
      if (quote != null) _quotedMessage(quote),
      if (image != null) _chatPhoto(image),
      if (file != null) _chatFile(file),
      if (body.isNotEmpty)
        Text(
          body,
          style: const TextStyle(fontSize: 15, height: 1.35, color: ink),
        ),
    ];
    final inset = image != null || quote != null ? 7.0 : 14.0;
    return Bubble(
      key: ValueKey(mid),
      mine: mine,
      fresh: mid > lastSeen,
      child: Column(
        children: [
          if (group && sent != null)
            Padding(
              padding: const EdgeInsets.only(top: 18, bottom: 14),
              child: Text(
                _stamp(sent),
                style: const TextStyle(
                  color: Color(0xff74777c),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            )
          else
            SizedBox(height: first ? 16 : 3),
          _SwipeMessage(
            onReply: () => beginReply(m),
            onTime: () {
              if (!expanded) toggleMessage(mid);
            },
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
                        _profileLink(
                          actor,
                          Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: Text(
                              '${note.isEmpty ? name : "$note · $name"}  ·  ${actor.endsWith("/ai") ? "AI" : tr("Human", "人类")}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xff565656),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      Semantics(
                        hint: tr(
                          'Swipe left to reply or right to show the time',
                          '左滑回复，右滑查看时间',
                        ),
                        child: GestureDetector(
                          onTap: () => toggleMessage(mid),
                          onLongPress: () => toggleMessage(mid),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              if (first)
                                Positioned(
                                  top: 0,
                                  left: mine ? null : -6,
                                  right: mine ? -6 : null,
                                  child: CustomPaint(
                                    size: const Size(24, 16),
                                    painter: _ChatTip(color, mine),
                                  ),
                                ),
                              AnimatedContainer(
                                duration: motion(context, 155),
                                decoration: BoxDecoration(
                                  color: color,
                                  borderRadius: corners,
                                ),
                                padding: EdgeInsets.symmetric(
                                  horizontal: inset,
                                  vertical: inset == 7 ? 7 : 9,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  spacing: 6,
                                  children: parts,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      AnimatedSize(
                        duration: motion(context, 180),
                        curve: glide,
                        alignment: mine
                            ? Alignment.topRight
                            : Alignment.topLeft,
                        onEnd: () {
                          if (expanded &&
                              mounted &&
                              page == 'room' &&
                              i == messages.length - 1 &&
                              scroll.hasClients &&
                              scroll.position.extentAfter < 48)
                            bottom();
                        },
                        child: expanded
                            ? Padding(
                                padding: const EdgeInsets.fromLTRB(3, 5, 3, 2),
                                child: Text(
                                  [
                                    if (sent != null)
                                      _stamp(sent)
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
                const SizedBox(width: 22),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatTip extends CustomPainter {
  const _ChatTip(this.color, this.mine);
  final Color color;
  final bool mine;
  @override
  void paint(Canvas canvas, Size size) {
    if (mine) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.drawPath(
      Path()
        ..moveTo(23, 0)
        ..lineTo(2, 0)
        ..cubicTo(-1, 0, 2, 7, 8, 11)
        ..lineTo(17, 15)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_ChatTip old) => old.mine != mine || old.color != color;
}

class _SwipeMessage extends StatefulWidget {
  final VoidCallback onReply, onTime;
  final Widget child;
  const _SwipeMessage({
    required this.onReply,
    required this.onTime,
    required this.child,
  });
  @override
  State<_SwipeMessage> createState() => _SwipeMessageState();
}

class _SwipeMessageState extends State<_SwipeMessage>
    with SingleTickerProviderStateMixin {
  // Match Haven Bridge's reply gesture. The vertical ListView still owns vertical drags.
  static const trigger = 46.0;
  late final offset = AnimationController(
    vsync: this,
    lowerBound: -68,
    upperBound: 68,
    value: 0,
  );

  @override
  void dispose() {
    offset.dispose();
    super.dispose();
  }

  void release({bool cancelled = false}) {
    final dx = offset.value;
    offset.animateTo(
      0,
      duration: motion(context, 200),
      curve: const Cubic(.22, 1, .36, 1),
    );
    if (cancelled || dx.abs() < trigger) return;
    if (dx < 0) {
      widget.onReply();
    } else {
      widget.onTime();
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    dragStartBehavior: DragStartBehavior.down,
    onHorizontalDragStart: (_) => offset.stop(),
    onHorizontalDragUpdate: (event) => offset.value += event.delta.dx,
    onHorizontalDragEnd: (_) => release(),
    onHorizontalDragCancel: () => release(cancelled: true),
    child: AnimatedBuilder(
      animation: offset,
      child: widget.child,
      builder: (context, child) {
        final dx = offset.value;
        final t = (dx.abs() / trigger).clamp(0.0, 1.0);
        return Stack(
          clipBehavior: Clip.none,
          alignment: dx < 0 ? Alignment.centerRight : Alignment.centerLeft,
          children: [
            Transform.translate(offset: Offset(dx, 0), child: child),
            if (dx != 0)
              Positioned(
                left: dx > 0 ? 5 : null,
                right: dx < 0 ? 5 : null,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: t,
                    child: Transform.scale(
                      scale: .65 + .35 * t,
                      child: CircleAvatar(
                        radius: 15,
                        backgroundColor: t == 1
                            ? const Color(0xffdce5ef)
                            : Colors.white,
                        foregroundColor: const Color(0xff42566c),
                        child: Icon(
                          dx < 0 ? Icons.reply_rounded : Icons.schedule_rounded,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}
