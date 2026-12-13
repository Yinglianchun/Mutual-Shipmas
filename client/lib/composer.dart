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

  Widget draftPanel() {
    final quote = replying;
    final image = pendingImage;
    final file = pendingAttachment;
    Widget row(
      Widget icon,
      String title,
      String? caption,
      VoidCallback cancel,
    ) => Padding(
      padding: const EdgeInsets.fromLTRB(13, 6, 4, 6),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
                if (caption != null)
                  Text(
                    caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: Colors.black54),
                  ),
              ],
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
      child: quote == null && image == null && file == null && !processingFile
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
                    row(
                      const Icon(
                        Icons.reply_rounded,
                        color: Color(0xff60738a),
                        size: 21,
                      ),
                      tr(
                        'Replying to ${_displayName(quote['author'])}',
                        '回复 ${_displayName(quote['author'])}',
                      ),
                      messagePreview(quote),
                      () {
                        replying = null;
                        refreshComposer();
                      },
                    ),
                  if (processingFile)
                    const LinearProgressIndicator(minHeight: 2)
                  else if (image != null || file != null)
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
                      null,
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
