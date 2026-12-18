part of 'main.dart';

extension MessageComposer on _HomeState {
  String messagePreview(Obj row) => [
    if (row['image'] != null) tr('[Image]', '[图片]'),
    if (row['attachment'] != null) row['attachment']['name'],
    if (row['body'] != '') row['body'],
  ].join(' ');

  void downloadAttachment(Obj file) {
    web.HTMLAnchorElement()
      ..href = Uri.base.resolve(file['url']).toString()
      ..download = file['name']
      ..click();
  }

  void pickMessageFile() {
    final current = peer, owner = id;
    bool inRoom() =>
        mounted && page == 'room' && current == peer && owner == id;
    const images = ['image/jpeg', 'image/png', 'image/webp'];
    final picker = web.HTMLInputElement()
      ..type = 'file'
      ..accept = '${images.join(",")},.txt,.md,.pdf';
    picker.onChange.first.then((_) async {
      final file = picker.files?.item(0);
      if (!inRoom() || file == null || busy || processingFile) return;
      processingFile = true;
      refreshComposer();
      try {
        String? photo;
        Obj? attachment;
        if (images.contains(file.type)) {
          photo = await _preparePhoto(file);
        } else {
          if (file.size == 0 ||
              file.size > 300 * 1024 ||
              !RegExp(
                r'^.{1,100}\.(txt|md|pdf)$',
                caseSensitive: false,
              ).hasMatch(file.name)) {
            throw const FormatException();
          }
          final bytes = (await file.arrayBuffer().toDart).toDart.asUint8List();
          attachment = {'name': file.name, 'data': base64Encode(bytes)};
        }
        if (!inRoom()) return;
        pendingImage = photo;
        pendingAttachment = attachment;
      } catch (_) {
        if (inRoom())
          _notice(
            context,
            tr(
              'Choose a JPG, PNG, WebP, or a TXT, MD or PDF file up to 300 KB.',
              '请选择 JPG、PNG、WebP 图片，或 300 KB 以内的 TXT、MD、PDF 文件。',
            ),
          );
      } finally {
        processingFile = false;
        if (mounted) refreshComposer();
      }
    });
    picker.click();
  }

  // Keep the mention separate from the editable text. The label is private to this viewer.
  void mentionActor(String actor) {
    if (page != 'room' ||
        busy ||
        actor == '$id/human' ||
        !_groupPairs(peer).contains(actor.split('/').first))
      return;
    if (mentionTargets.add(actor)) refreshComposer();
    inputFocus.requestFocus();
  }

  Future<void> chooseMention() async {
    final room = peer, owner = id;
    final members = [
      for (final key in _groupPairs(room)) ...[
        '$key/ai',
        if (key != id) '$key/human',
      ],
    ];
    final chosen = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      constraints: const BoxConstraints(maxWidth: 460),
      builder: (ctx) => SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                tr('Mention someone', '提及群成员'),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            for (final actor in members)
              ListTile(
                leading: portrait(actor, size: 38),
                title: Text(
                  _displayName(actor),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  "${actor.endsWith('/ai') ? 'AI' : tr('Human', '人类')} · @${actor.split('/').first}",
                ),
                trailing: mentionTargets.contains(actor)
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(ctx, actor),
              ),
          ],
        ),
      ),
    );
    if (mounted && room == peer && id == owner && chosen != null)
      mentionActor(chosen);
  }

  void restoreUnsentText(String text, List<String> targets) {
    if (input.text.isEmpty && mentionTargets.isEmpty) {
      mentionTargets.addAll(targets);
      refreshComposer();
      input.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
      _notice(context, tr('Couldn’t send. Try again.', '发送失败，请重试。'));
      return;
    }
    // Keep the new draft separate and let the sender recover the previous one.
    showDialog<void>(
      context: context,
      builder: (ctx) => _MutualDialog(
        title: Text(tr('Previous message not sent', '上一条消息未发送')),
        content: SelectableText(
          [
            for (final target in targets) '@${_displayName(target)}',
            text,
          ].join(' '),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('Close', '关闭')),
          ),
        ],
      ),
    );
  }

  Widget _composer() {
    final hasMedia = pendingImage != null || pendingAttachment != null;
    bool canSend() =>
        page == 'room' &&
        !busy &&
        !processingFile &&
        (hasMedia || mentionTargets.isNotEmpty || input.text.trim().isNotEmpty);
    void send() {
      if (!canSend()) return;
      final body = input.text.trim();
      final targets = mentionTargets.toList();
      mentionTargets.clear();
      input.clear();
      load(
        op: 'send',
        args: {
          'peer': peer,
          'room': 'shared',
          'body': body,
          if (targets.isNotEmpty) 'mentionTargets': targets,
          if (replying != null) 'replyTo': replying!['id'],
          if (pendingImage != null) 'image': pendingImage,
          if (pendingAttachment != null) 'attachment': pendingAttachment,
        },
      );
    }

    return TextFieldTapRegion(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 14, 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                key: composerField,
                controller: input,
                focusNode: inputFocus,
                minLines: 1,
                maxLines: 5,
                maxLength: 2000,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                textAlignVertical: TextAlignVertical.center,
                decoration: InputDecoration(
                  counterText: '',
                  isDense: true,
                  suffixIconConstraints: const BoxConstraints.tightFor(
                    width: 44,
                    height: 44,
                  ),
                  suffixIcon: _RoomControl(
                    dimension: 44,
                    label: tr('Mention someone', '提及群成员'),
                    onTap: busy ? null : chooseMention,
                    child: const Icon(
                      Icons.alternate_email_rounded,
                      size: 21,
                      color: Color(0xff52677a),
                    ),
                  ),
                  prefixIconConstraints: const BoxConstraints.tightFor(
                    width: 44,
                    height: 44,
                  ),
                  prefixIcon: _RoomControl(
                    label: tr('Add an image or file', '添加图片或文件'),
                    onTap: busy || processingFile ? null : pickMessageFile,
                    child: processingFile
                        ? const _FileProgress()
                        : const Icon(Icons.add_rounded, size: 25),
                  ),
                  hintText: tr(
                    "Message as ${me['human']}",
                    "以 ${me['human']} 的身份发言",
                  ),
                  hintStyle: const TextStyle(
                    fontSize: 15,
                    color: Color(0xff888888),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  hoverColor: Colors.transparent,
                  contentPadding: EdgeInsets.zero,
                  border: const OutlineInputBorder(
                    borderSide: BorderSide.none,
                    borderRadius: BorderRadius.all(Radius.circular(29)),
                  ),
                ),
              ),
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: input,
              builder: (_, _, _) {
                final enabled = canSend();
                return _RoomControl(
                  label: busy ? tr('Sending', '发送中') : tr('Send', '发送'),
                  onTap: enabled ? send : null,
                  scale: .86,
                  dimension: 48,
                  child: AnimatedContainer(
                    duration: motion(context, 155),
                    curve: glide,
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: enabled || busy ? ink : const Color(0xffe2e2e2),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: busy
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : CustomPaint(
                            size: const Size.square(22),
                            painter: _SendArrow(
                              enabled ? Colors.white : const Color(0xff969696),
                            ),
                          ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget draftPanel() {
    final quote = replying;
    final image = pendingImage;
    final file = pendingAttachment;
    Widget row(Widget icon, String title, VoidCallback cancel) => Padding(
      padding: const EdgeInsets.fromLTRB(13, 6, 4, 6),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
          ),
          IconButton(
            tooltip: tr('Remove', '移除'),
            onPressed: busy ? null : cancel,
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        ],
      ),
    );
    return AnimatedSize(
      alignment: Alignment.bottomCenter,
      curve: glide,
      duration: motion(context, 185),
      child:
          quote == null &&
              image == null &&
              file == null &&
              mentionTargets.isEmpty
          ? const SizedBox.shrink()
          : Container(
              margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (mentionTargets.isNotEmpty)
                    SizedBox(
                      height: 50,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        children: [
                          for (final actor in mentionTargets)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: InputChip(
                                avatar: portrait(actor, size: 22),
                                label: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth:
                                        MediaQuery.sizeOf(context).width * .44,
                                  ),
                                  child: Text(
                                    '@${_displayName(actor)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                side: BorderSide.none,
                                backgroundColor: const Color(0xffeaf0f6),
                                deleteIcon: const Icon(
                                  Icons.close_rounded,
                                  size: 16,
                                ),
                                deleteButtonTooltipMessage: tr(
                                  'Remove mention',
                                  '移除提及',
                                ),
                                onDeleted: () {
                                  mentionTargets.remove(actor);
                                  refreshComposer();
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (quote != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 12, right: 4),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.reply_rounded,
                            color: Color(0xff60738a),
                            size: 18,
                          ),
                          Expanded(child: quoteLink(quote, draft: true)),
                          IconButton(
                            tooltip: tr('Cancel reply', '取消回复'),
                            onPressed: busy
                                ? null
                                : () {
                                    replying = null;
                                    refreshComposer();
                                  },
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                        ],
                      ),
                    ),
                  if (image != null || file != null)
                    row(
                      image == null
                          ? const Icon(Icons.description_outlined, size: 22)
                          : ClipRRect(
                              borderRadius: BorderRadius.circular(7),
                              child: Image(
                                image: _photoSource(image),
                                width: 44,
                                height: 44,
                                fit: BoxFit.cover,
                              ),
                            ),
                      file?['name'] ?? tr('Image', '图片'),
                      () {
                        pendingImage = null;
                        pendingAttachment = null;
                        refreshComposer();
                      },
                    ),
                ],
              ),
            ),
    );
  }
}

class _RoomControl extends StatelessWidget {
  const _RoomControl({
    required this.label,
    required this.onTap,
    required this.child,
    this.scale = .94,
    this.dimension = 58,
  });
  final String label;
  final VoidCallback? onTap;
  final Widget child;
  final double scale, dimension;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: dimension,
    child: IconButton(
      tooltip: label,
      onPressed: onTap,
      style: IconButton.styleFrom(
        padding: EdgeInsets.zero,
        shape: const RoundedRectangleBorder(),
        foregroundColor: ink,
        overlayColor: Colors.transparent,
      ),
      icon: IgnorePointer(
        ignoring: onTap == null,
        child: Press(
          scale: scale,
          child: Center(child: child),
        ),
      ),
    ),
  );
}

class _FileProgress extends StatelessWidget {
  const _FileProgress();

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: motion(context, 460),
    tween: Tween(begin: 0, end: 1),
    curve: const Interval(.7, 1, curve: Curves.easeOut),
    builder: (_, t, _) => Stack(
      alignment: Alignment.center,
      children: [
        Opacity(opacity: 1 - t, child: const Icon(Icons.add_rounded, size: 25)),
        if (t > 0)
          Opacity(
            opacity: t,
            child: const SizedBox.square(
              dimension: 17,
              child: CircularProgressIndicator(strokeWidth: 2, color: ink),
            ),
          ),
      ],
    ),
  );
}

class _SendArrow extends CustomPainter {
  const _SendArrow(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    // A single folded arrowhead with a soft tip and a narrow notch.
    final arrow = Path()
      ..moveTo(9.5, 3.7)
      ..quadraticBezierTo(11, 1.2, 12.5, 3.7)
      ..lineTo(19.8, 17)
      ..cubicTo(20.7, 18.8, 19.1, 20, 17.5, 19.2)
      ..lineTo(13.4, 17)
      ..quadraticBezierTo(12.2, 16.5, 12, 15.3)
      ..lineTo(11, 9.4)
      ..lineTo(10, 15.3)
      ..quadraticBezierTo(9.8, 16.5, 8.6, 17)
      ..lineTo(4.5, 19.2)
      ..cubicTo(2.9, 20, 1.3, 18.8, 2.2, 17)
      ..close();
    canvas.drawPath(arrow, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SendArrow old) => old.color != color;
}
