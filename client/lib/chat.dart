part of 'main.dart';

extension Conversation on _HomeState {
  bool get inChat => page == 'room' || page == 'private';
  List get chatMessages {
    final rows =
        data?[page == 'private' ? 'privateRooms' : 'rooms']?[peer] as List? ??
        const [];
    final sent = guidePick?.line;
    return sent == null || !tourChat ? rows : [...rows, sent];
  }

  Widget room() {
    final messages = chatMessages;
    final privateChat = page == 'private';
    final heading = privateChat ? _displayName('$peer/ai') : chatTitle(peer);
    void details() {
      if (privateChat) {
        _friendDetails(person(peer), data!['states'][peer] ?? 'private');
      } else {
        openGroupDetails(peer);
      }
    }

    // The list paints into the space behind the draft and input. Its hit
    // region stops above them, even while a reply is expanding.
    const overlap = 60.0;
    return ClipRect(
      child: Column(
        children: [
          Expanded(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  bottom: -overlap,
                  child: Listener(
                    onPointerDown: (_) => revealSequence++,
                    onPointerSignal: (_) => revealSequence++,
                    child: ListView.builder(
                      controller: scroll,
                      physics: const _RoomPhysics(),
                      scrollCacheExtent: const ScrollCacheExtent.viewport(1),
                      padding: const EdgeInsets.fromLTRB(
                        18,
                        60,
                        18,
                        overlap + 24,
                      ),
                      itemCount: messages.length,
                      itemBuilder: (_, i) => messageLine(messages, i),
                    ),
                  ),
                ),
                if (privateChat && messages.isEmpty)
                  Center(child: hint(tr('No messages yet', '还没有私聊消息'))),
                if (!privateChat && messages.isEmpty)
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        groupPortrait(peer, 64),
                        const SizedBox(height: 14),
                        hint(tr('Say hello to the group', '跟大家打个招呼吧')),
                      ],
                    ),
                  ),
                if (tourGroup && ['snow', 'journal', 'news'].contains(tourStep))
                  const Positioned.fill(child: _FirstSnow()),
                if (tourGroup && ['farewell', 'done'].contains(tourStep))
                  Positioned.fill(
                    child: _FirstSnow(
                      key: const ValueKey('farewell'),
                      settled: tourStep == 'done',
                    ),
                  ),
                const Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: _FrostEdge(top: true),
                ),
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: -overlap,
                  child: _FrostEdge(top: false),
                ),
                Positioned(
                  right: 10,
                  bottom: 4,
                  child: ListenableBuilder(
                    listenable: scroll,
                    builder: (_, child) {
                      final visible =
                          scroll.positions.length == 1 &&
                          scroll.position.hasContentDimensions &&
                          scroll.position.extentAfter > 72;
                      return IgnorePointer(
                        ignoring: !visible,
                        child: AnimatedOpacity(
                          opacity: visible ? 1 : 0,
                          duration: motion(context, 155),
                          curve: glide,
                          child: AnimatedScale(
                            scale: visible ? 1 : .92,
                            duration: motion(context, 155),
                            curve: glide,
                            child: child,
                          ),
                        ),
                      );
                    },
                    child: _RoomControl(
                      dimension: 46,
                      label: tr('Back to latest', '回到最新消息'),
                      onTap: returnToLatest,
                      child: const Material(
                        shape: CircleBorder(
                          side: BorderSide(color: Colors.white),
                        ),
                        elevation: 4,
                        shadowColor: Color(0x44505c6d),
                        color: Color(0xfafafafa),
                        child: SizedBox.square(
                          dimension: 33,
                          child: Icon(
                            Icons.arrow_downward_rounded,
                            size: 19,
                            color: ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: 58,
                  child: Row(
                    children: [
                      _RoomControl(
                        label: tr('Back', '返回'),
                        onTap: () => go('inbox'),
                        child: const Icon(Icons.chevron_left_rounded, size: 29),
                      ),
                      Expanded(
                        child: _RoomControl(
                          label: heading,
                          onTap: details,
                          child: Text(
                            heading,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: ink,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      _RoomControl(
                        label: privateChat
                            ? tr('Chat details', '私聊资料')
                            : tr('Group details', '群资料'),
                        onTap: details,
                        child: const Icon(Icons.more_horiz_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (tourChat) guidePanel(),
          if (privateChat && !tourChat)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
              child: Text(
                tr('AI chat · Read only', 'AI 私聊 · 仅可查看'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Colors.black54),
              ),
            )
          else if (!privateChat) ...[
            draftPanel(),
            _composer(),
          ],
        ],
      ),
    );
  }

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
    final sampleAI = ai && profile['blankCard'] == true;
    if (sampleAI && !inChat) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xffebedef),
          borderRadius: BorderRadius.circular(size * .32),
        ),
        child: Icon(
          Icons.person_outline_rounded,
          size: size * .6,
          color: Colors.black45,
        ),
      );
    }
    return _Portrait(
      name: speaker(actor),
      ai: ai,
      size: size,
      color: portraitColor(key, ai),
      photo: sampleAI
          ? '/guest-art/beacon.jpg'
          : profile[ai ? 'avatar' : 'humanAvatar'],
    );
  }

  Widget _profileLink(
    String actor,
    Widget child, {
    VoidCallback? onLongPress,
  }) => MouseRegion(
    cursor: SystemMouseCursors.click,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => openActor(actor),
      onLongPress: onLongPress,
      child: Press(child: child),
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

  Widget _chatPhoto(String url) => _PhotoLink(
    url,
    tr('Close', '关闭'),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(13),
      child: Image(
        image: _photoSource(url),
        width: 212,
        height: 155,
        fit: BoxFit.cover,
        semanticLabel: tr('View image', '查看图片'),
        errorBuilder: (_, _, _) => const Padding(
          padding: EdgeInsets.all(8),
          child: Icon(Icons.broken_image_outlined, color: Colors.black45),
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

  Widget quoteLink(Obj quote, {bool draft = false}) {
    final name = _displayName(quote['author']);
    final text = messagePreview(quote).replaceAll(RegExp(r'\s+'), ' ');
    final author = !draft && name.characters.length > 7
        ? '${name.characters.take(7)}…'
        : name;
    final line = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: zh ? '$author：' : '$author: ',
            style: const TextStyle(
              fontWeight: FontWeight.w500,
              color: Color(0xff585b60),
            ),
          ),
          TextSpan(text: text),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: draft ? 13 : 11,
        height: draft ? 1.3 : 1.2,
        color: const Color(0xff686b70),
      ),
    );
    return Semantics(
      button: true,
      hint: tr('Jump to original message', '跳转到原消息'),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(5),
          onTap: () => revealMessage(quote['id']),
          child: draft
              ? Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 14,
                  ),
                  child: line,
                )
              : Container(
                  // Keep the clear space around the strip tappable.
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  constraints: const BoxConstraints(maxWidth: 148),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xffe9e9ea),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: line,
                ),
        ),
      ),
    );
  }

  Widget messageLine(List messages, int i) {
    final m = messages[i] as Obj;
    final actor = m['author'] as String, mid = m['id'] as int;
    final myAI = actor == '$id/ai';
    // Placement is independent of who sent the message and gets a receipt.
    final mine = page == 'private' ? myAI : actor == '$id/human';
    final canMention = page == 'room' && !mine && !busy;
    final alignRight = page == 'room' && myAI ? groupAIOnRight : mine;
    final sent = _sent(m);
    final quote = m['replyTo'] as Obj?;
    final group = i == 0 || _separate(_sent(messages[i - 1]), sent);
    // A quote closes its sender's bubble group without adding a timestamp.
    final first =
        avatarPerBubble ||
        group ||
        messages[i - 1]['author'] != actor ||
        messages[i - 1]['replyTo'] != null;
    final last =
        avatarPerBubble ||
        quote != null ||
        i == messages.length - 1 ||
        messages[i + 1]['author'] != actor ||
        _separate(sent, _sent(messages[i + 1]));
    final name = speaker(actor), note = aliasFor(actor);
    final sampleAI = actor == '$id/ai' && me['blankCard'] == true;
    final label = [
      if (note.isNotEmpty) note,
      name,
      if (!sampleAI) actor.endsWith('/ai') ? 'AI' : tr('Human', '人类'),
    ].join(' · ');
    final color = mine || myAI ? _HomeState.tones[themeIndex] : Colors.white;
    BorderRadius corners(bool top, bool bottom) => BorderRadiusDirectional.only(
      topStart: Radius.circular(first && top ? 20 : 4),
      bottomStart: Radius.circular(last && bottom ? 20 : 4),
      topEnd: const Radius.circular(20),
      bottomEnd: const Radius.circular(20),
    ).resolve(alignRight ? TextDirection.rtl : TextDirection.ltr);
    final count = m['readers'] ?? 0;
    final recipients = m['recipients'] ?? groupSize(peer) - 1;
    final receipt = count == 0
        ? tr('Sent', '已发送')
        : tr('Read by $count of $recipients', '$count/$recipients 已读');
    final expanded = shownMessage == mid;
    final body = m['body'] as String? ?? '';
    final image = m['image'] as String?;
    final file = m['attachment'] as Obj?;
    final recording = m['recording'] as String?;
    final parts = bubbleText(body);
    final rows = avatarPerBubble ? parts.length : 1;
    Widget bubble(int index) {
      final end = index == parts.length - 1;
      final photo = end && image != null;
      return AnimatedContainer(
        duration: motion(context, 155),
        curve: glide,
        decoration: BoxDecoration(
          color: color,
          borderRadius: corners(
            avatarPerBubble || index == 0,
            avatarPerBubble || end,
          ),
          boxShadow: [
            if (highlightedMessage == mid)
              const BoxShadow(
                color: Color(0x706581a0),
                spreadRadius: 2,
                blurRadius: 3,
              ),
          ],
        ),
        padding: EdgeInsets.symmetric(
          horizontal: photo ? 7 : 14,
          vertical: photo ? 7 : 9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            if (photo) _chatPhoto(image),
            if (end && file != null) _chatFile(file),
            if (end && recording != null)
              recordingContent(recording)
            else if (parts[index].isNotEmpty)
              Text(
                parts[index],
                style: const TextStyle(fontSize: 15, height: 1.35, color: ink),
              ),
          ],
        ),
      );
    }

    final fresh = mid > lastSeen;
    final picked = tourChat && guidePick?.line?['id'] == mid;
    Widget buildRow(int row) {
      final tail = row == rows - 1;
      return Column(
        children: [
          if (row == 0 && group && sent != null)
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
            SizedBox(height: first ? 16 : 5),
          _SwipeMessage(
            onReply: page == 'room' ? () => beginReply(m) : null,
            onTime: () {
              if (!expanded) toggleMessage(mid);
            },
            child: Row(
              textDirection: alignRight ? TextDirection.rtl : TextDirection.ltr,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                first
                    ? Semantics(
                        button: true,
                        hint: canMention ? tr('Hold to mention', '长按提及') : null,
                        label:
                            '${tr("View profile", "查看主页")} · ${speaker(actor)}',
                        child: _profileLink(
                          actor,
                          SizedBox(
                            width: 44,
                            height: 44,
                            child: Align(
                              alignment: alignRight
                                  ? Alignment.topRight
                                  : Alignment.topLeft,
                              child: portrait(actor),
                            ),
                          ),
                          onLongPress: canMention
                              ? () => mentionActor(actor)
                              : null,
                        ),
                      )
                    : const SizedBox(width: 44),
                Flexible(
                  child: Column(
                    crossAxisAlignment: alignRight
                        ? CrossAxisAlignment.end
                        : CrossAxisAlignment.start,
                    children: [
                      if (first)
                        _profileLink(
                          actor,
                          Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: Text(
                              label,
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
                        hint: page == 'private'
                            ? tr('Swipe right to show the time', '右滑查看时间')
                            : tr(
                                'Swipe left to reply or right to show the time',
                                '左滑回复，右滑查看时间',
                              ),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => toggleMessage(mid),
                          onLongPress: () => toggleMessage(mid),
                          child: _BubbleArrival(
                            fresh: fresh,
                            source: picked && rows == 1
                                ? guidePick?.source
                                : page == 'room' &&
                                      mine &&
                                      fresh &&
                                      input.text.isEmpty &&
                                      parts.length == 1 &&
                                      image == null &&
                                      file == null
                                ? _origin(composerField.currentContext)
                                : null,
                            text: body,
                            color: color,
                            corners: corners(true, true),
                            delayReply:
                                !mine &&
                                i > 0 &&
                                messages[i - 1]['id'] > lastSeen &&
                                messages[i - 1]['author'] == '$id/human',
                            child: Column(
                              key: row == 0
                                  ? messageKeys.putIfAbsent(
                                      mid,
                                      () => GlobalKey(),
                                    )
                                  : null,
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: alignRight
                                  ? CrossAxisAlignment.end
                                  : CrossAxisAlignment.start,
                              spacing: 5,
                              children: avatarPerBubble
                                  ? [bubble(row)]
                                  : List.generate(parts.length, bubble),
                            ),
                          ),
                        ),
                      ),
                      if (tail && quote != null) quoteLink(quote),
                      if (tail)
                        AnimatedSize(
                          duration: motion(context, 180),
                          curve: glide,
                          alignment: alignRight
                              ? Alignment.topRight
                              : Alignment.topLeft,
                          onEnd: () {
                            if (expanded &&
                                mounted &&
                                inChat &&
                                i == messages.length - 1 &&
                                scroll.hasClients &&
                                scroll.position.extentAfter < 48)
                              bottom();
                          },
                          child: expanded
                              ? Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    3,
                                    5,
                                    3,
                                    2,
                                  ),
                                  child: Text(
                                    [
                                      if (sent != null)
                                        _stamp(sent)
                                      else
                                        tr('Time unavailable', '时间未知'),
                                      if (mine && page == 'room') receipt,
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
      );
    }

    return KeyedSubtree(
      key: ValueKey(mid),
      child: rows == 1
          ? buildRow(0)
          : Column(children: List.generate(rows, buildRow)),
    );
  }
}

class _SwipeMessage extends StatefulWidget {
  final VoidCallback? onReply;
  final VoidCallback onTime;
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
      widget.onReply?.call();
    } else {
      widget.onTime();
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    dragStartBehavior: DragStartBehavior.down,
    onHorizontalDragStart: (_) => offset.stop(),
    onHorizontalDragUpdate: (event) {
      final next = offset.value + event.delta.dx;
      offset.value = widget.onReply == null && next < 0 ? 0 : next;
    },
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

class _RoomController extends ScrollController {
  double? restoreOffset;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _RoomPosition(
    physics: physics,
    context: context,
    oldPosition: oldPosition,
    restoreOffset: restoreOffset,
  );
}

class _RoomPosition extends ScrollPositionWithSingleContext {
  _RoomPosition({
    required super.physics,
    required super.context,
    super.oldPosition,
    required double? restoreOffset,
  }) : openAtEnd = restoreOffset == null && oldPosition == null,
       super(initialPixels: restoreOffset ?? 0, keepScrollOffset: false);

  final bool openAtEnd;

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    // A lazy list can revise its estimated height several times. Let it lay
    // out the actual last bubble before the first frame becomes visible.
    final delta = maxScrollExtent - pixels;
    if (openAtEnd &&
        !hasContentDimensions &&
        delta.isFinite &&
        delta.abs() >= .5) {
      correctBy(delta);
      return false;
    }
    return super.applyContentDimensions(minScrollExtent, maxScrollExtent);
  }
}

// Stay at the end through reflow, keyboard changes and late font loads.
// Leave people reading older messages in place.
class _RoomPhysics extends ScrollPhysics {
  const _RoomPhysics({super.parent});
  @override
  _RoomPhysics applyTo(ScrollPhysics? ancestor) =>
      _RoomPhysics(parent: buildParent(ancestor));

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) {
    if (!isScrolling &&
        (oldPosition.maxScrollExtent - oldPosition.pixels).abs() < 1 &&
        newPosition.maxScrollExtent.isFinite) {
      return newPosition.maxScrollExtent;
    }
    return super.adjustPositionForNewDimensions(
      oldPosition: oldPosition,
      newPosition: newPosition,
      isScrolling: isScrolling,
      velocity: velocity,
    );
  }
}

class _FrostEdge extends StatelessWidget {
  const _FrostEdge({required this.top});
  final bool top;
  @override
  Widget build(BuildContext context) {
    final edge = top ? Alignment.topCenter : Alignment.bottomCenter;
    return IgnorePointer(
      child: SizedBox(
        height: 80,
        child: Stack(
          alignment: edge,
          children: [
            // Each narrower strip blurs the result of the wider one.
            for (final (height, sigma) in const [
              (80.0, .6),
              (74.0, 1.25),
              (67.0, 2.3),
              (58.0, 5.2),
            ])
              ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                  child: SizedBox(width: double.infinity, height: height),
                ),
              ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: edge,
                    end: -edge,
                    colors: const [
                      paper,
                      Color(0xe0f5f5f5),
                      Color(0x99f5f5f5),
                      Color(0x00f5f5f5),
                    ],
                    stops: const [0, .48, .78, 1],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
