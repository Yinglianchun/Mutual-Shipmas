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
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                tr(
                  'Choose a JPG, PNG, WebP, or a TXT, MD or PDF file up to 300 KB.',
                  '请选择 JPG、PNG、WebP 图片，或 300 KB 以内的 TXT、MD、PDF 文件。',
                ),
              ),
            ),
          );
      } finally {
        processingFile = false;
        if (mounted) refreshComposer();
      }
    });
    picker.click();
  }

  Widget _composer() {
    final hasMedia = pendingImage != null || pendingAttachment != null;
    bool canSend() =>
        !busy && !processingFile && (hasMedia || input.text.trim().isNotEmpty);
    void send() {
      if (!canSend()) return;
      load(
        op: 'send',
        args: {
          'peer': peer,
          'room': 'shared',
          'body': input.text.trim(),
          if (replying != null) 'replyTo': replying!['id'],
          if (pendingImage != null) 'image': pendingImage,
          if (pendingAttachment != null) 'attachment': pendingAttachment,
        },
      );
    }

    return TextFieldTapRegion(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 5, 6, 9),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: input,
                focusNode: inputFocus,
                onSubmitted: (_) => send(),
                maxLength: 2000,
                textInputAction: TextInputAction.send,
                textAlignVertical: TextAlignVertical.center,
                decoration: InputDecoration(
                  counterText: '',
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
                  contentPadding: const EdgeInsets.only(right: 15),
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
                  child: AnimatedOpacity(
                    duration: motion(context, 170),
                    curve: glide,
                    opacity: enabled || busy ? 1 : .45,
                    child: CustomPaint(
                      painter: _SendOrb(busy),
                      child: SizedBox.square(
                        dimension: 46,
                        child: busy
                            ? const Center(
                                child: SizedBox.square(
                                  dimension: 17,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                ),
                              )
                            : null,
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
      child: quote == null && image == null && file == null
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
  });
  final String label;
  final VoidCallback? onTap;
  final Widget child;
  final double scale;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 58,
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

class _SendOrb extends CustomPainter {
  const _SendOrb(this.busy);
  final bool busy;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final center = bounds.center;
    final radius = size.shortestSide / 2;
    final shell = Path()..addOval(bounds);
    canvas.drawShadow(shell, const Color(0x75000000), 3, false);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff989898), Color(0xff353535), Color(0xff707070)],
        ).createShader(bounds),
    );
    final glass = bounds.deflate(2.2);
    canvas.drawOval(
      glass,
      Paint()
        ..shader = const RadialGradient(
          colors: [
            Color(0xff121212),
            Color(0xff252525),
            Color(0xff505050),
            Color(0xffa2a2a2),
            Color(0xfffafafa),
            Color(0xff8e8e8e),
          ],
          stops: [0, .38, .67, .86, .95, 1],
        ).createShader(glass),
    );
    canvas.drawOval(
      glass,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x88ffffff), Color(0x00ffffff), Color(0x22000000)],
          stops: [0, .44, 1],
        ).createShader(glass),
    );
    if (busy) return;
    canvas.translate(center.dx, center.dy);
    final arrow = Path()
      ..moveTo(-5.3, -6.2)
      ..quadraticBezierTo(-4.8, -7.3, -3.3, -6.6)
      ..lineTo(7, -1.4)
      ..quadraticBezierTo(9.1, 0, 7, 1.4)
      ..lineTo(-3.3, 6.6)
      ..quadraticBezierTo(-6.4, 7.8, -5.1, 4.4)
      ..lineTo(-3.3, 1.4)
      ..quadraticBezierTo(-2.9, .8, -2.1, .7)
      ..lineTo(2.6, 0)
      ..lineTo(-2.1, -.7)
      ..quadraticBezierTo(-2.9, -.8, -3.3, -1.4)
      ..lineTo(-5.1, -4.4)
      ..quadraticBezierTo(-5.8, -5.6, -5.3, -6.2)
      ..close();
    canvas.drawShadow(arrow, Colors.black, 2, false);
    canvas.drawPath(arrow, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_SendOrb old) => old.busy != busy;
}
