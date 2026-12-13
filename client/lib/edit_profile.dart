part of 'main.dart';

ImageProvider _photoSource(String url) {
  if (url.startsWith('data:'))
    return MemoryImage(base64Decode(url.split(',').last));
  return NetworkImage(Uri.base.resolve(url).toString());
}

class _Portrait extends StatelessWidget {
  final String name;
  final String? photo;
  final bool ai;
  final double size;
  final Color color;

  const _Portrait({
    required this.name,
    required this.ai,
    required this.size,
    required this.photo,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final url = photo;
    final initial = Center(
      child: Text(
        name.isEmpty ? '?' : name.characters.first,
        style: TextStyle(
          fontFamily: 'DM',
          fontSize: size * .47,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * (ai ? .32 : .5)),
      child: SizedBox.square(
        dimension: size,
        child: ColoredBox(
          color: color,
          child: url == null
              ? initial
              : Image(
                  image: _photoSource(url),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => initial,
                ),
        ),
      ),
    );
  }
}

// Only send the thumbnail. The original photo and its metadata stay on the device.
Future<String> _thumbnail(web.File file) async {
  final url = web.URL.createObjectURL(file);
  try {
    final image = web.HTMLImageElement()..src = url;
    await image.decode().toDart;
    final w = image.naturalWidth, h = image.naturalHeight;
    final side = w < h ? w : h;
    const size = 288;
    final canvas = web.HTMLCanvasElement()
      ..width = size
      ..height = size;
    canvas.context2D
      ..fillStyle = '#ffffff'.toJS
      ..fillRect(0, 0, size, size)
      ..drawImage(
        image,
        (w - side) / 2,
        (h - side) / 2,
        side,
        side,
        0,
        0,
        size,
        size,
      );
    return canvas.toDataUrl('image/jpeg', .86);
  } finally {
    web.URL.revokeObjectURL(url);
  }
}

class _ProfileEditor extends StatefulWidget {
  final Obj profile;
  final Color color;
  final bool ai;
  final String Function(String, String) tr;
  final Future<void> Function(Obj) save;
  const _ProfileEditor({
    required this.profile,
    required this.color,
    required this.ai,
    required this.tr,
    required this.save,
  });
  @override
  State<_ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<_ProfileEditor> {
  bool get ai => widget.ai;
  String tr(String en, String zh) => widget.tr(en, zh);
  late String name = widget.profile[ai ? 'name' : 'human'];
  late String bio = widget.profile[ai ? 'bio' : 'humanBio'] ?? '';
  late String tag = widget.profile['tag'] ?? '';
  late String tag2 = widget.profile['tag2'] ?? '';
  late final String? original = widget.profile[ai ? 'avatar' : 'humanAvatar'];
  late String? photo = original;
  bool saving = false, processing = false;
  String? error;

  void pickPhoto() {
    final picker = web.HTMLInputElement()
      ..type = 'file'
      ..accept = 'image/jpeg,image/png,image/webp';
    picker.onChange.first.then((_) async {
      final file = picker.files?.item(0);
      if (!mounted || file == null) return;
      setState(() {
        processing = true;
        error = null;
      });
      try {
        final result = await _thumbnail(file);
        if (mounted) setState(() => photo = result);
      } catch (_) {
        if (mounted)
          setState(
            () => error = tr(
              'Choose a JPG, PNG or WebP image.',
              '请选择 JPG、PNG 或 WebP 图片。',
            ),
          );
      } finally {
        if (mounted) setState(() => processing = false);
      }
    });
    picker.click();
  }

  // Unchanged captions on older cards remain editable without losing their text.
  bool get longUpper =>
      ai &&
      tag2.trim() != widget.profile['tag2'] &&
      !_CardTag.fits(tag2.trim(), true);
  bool get longLower =>
      ai &&
      tag.trim() != widget.profile['tag'] &&
      !_CardTag.fits(tag.trim(), false);

  Future<void> submit() async {
    if (saving || processing || longUpper || longLower || name.trim().isEmpty)
      return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.save({
        'role': ai ? 'ai' : 'human',
        'name': name.trim(),
        'bio': bio.trim(),
        if (ai) 'tag': tag.trim(),
        if (ai) 'tag2': tag2.trim(),
        if (photo != original) 'avatar': photo,
      });
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted)
        setState(() {
          saving = false;
          error = tr(
            'Could not save. Check your connection and try again.',
            '无法保存，请检查连接后重试。',
          );
        });
    }
  }

  Widget field(
    String label,
    String value,
    int limit,
    ValueChanged<String> change, {
    String? hint,
    String? counter,
    bool tooLong = false,
  }) => TextFormField(
    initialValue: value,
    enabled: !saving,
    maxLength: limit,
    keyboardType: TextInputType.text,
    minLines: 1,
    maxLines: limit > 20 ? 3 : 1,
    inputFormatters: [FilteringTextInputFormatter.singleLineFormatter],
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      counterText: tooLong ? '' : counter,
      errorText: tooLong
          ? tr('Shorten this line to fit the card.', '短句太长，请再精简一点。')
          : null,
      filled: true,
      fillColor: paper,
      border: OutlineInputBorder(
        borderSide: BorderSide.none,
        borderRadius: BorderRadius.circular(14),
      ),
    ),
    onChanged: change,
  );

  @override
  Widget build(BuildContext context) {
    final busy = saving || processing;
    return PopScope(
      canPop: !saving,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: saving ? null : () => Navigator.pop(context),
                    tooltip: tr('Cancel', '取消'),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  Expanded(
                    child: Text(
                      ai ? tr('Edit AI', '编辑小机') : tr('Edit profile', '编辑我的资料'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 19,
                      ),
                    ),
                  ),
                  Press(
                    child: FilledButton(
                      onPressed:
                          busy || longUpper || longLower || name.trim().isEmpty
                          ? null
                          : submit,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      child: saving
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(tr('Save', '保存')),
                    ),
                  ),
                ],
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(top: 16, bottom: 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Press(
                        child: GestureDetector(
                          onTap: busy ? null : pickPhoto,
                          child: Semantics(
                            button: true,
                            label: tr('Change photo', '更换头像'),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                if (ai)
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: VisitingCard.width,
                                    ),
                                    child: AspectRatio(
                                      aspectRatio: VisitingCard.ratio,
                                      child: VisitingCard(
                                        {
                                          ...widget.profile,
                                          'name': name.trim(),
                                          'bio': bio.trim(),
                                          'avatar': photo,
                                          'tag': tag.trim(),
                                          'tag2': tag2.trim(),
                                        },
                                        0,
                                        introduction: tr("Introduction", "自介"),
                                      ),
                                    ),
                                  )
                                else
                                  _Portrait(
                                    name: name.trim(),
                                    ai: ai,
                                    size: 88,
                                    photo: photo,
                                    color: widget.color,
                                  ),
                                Positioned(
                                  right: -4,
                                  top: ai ? -3 : null,
                                  bottom: ai ? null : -3,
                                  child: Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: ink,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 3,
                                      ),
                                    ),
                                    child: processing
                                        ? const CircularProgressIndicator(
                                            strokeWidth: 2,
                                          )
                                        : const Icon(
                                            Icons.camera_alt_outlined,
                                            color: Colors.white,
                                            size: 17,
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          TextButton(
                            onPressed: busy ? null : pickPhoto,
                            child: Text(tr('Change photo', '更换头像')),
                          ),
                          if (photo != null)
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => setState(() => photo = null),
                              child: Text(tr('Remove', '移除')),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      field(
                        tr('Display name', '名字'),
                        name,
                        20,
                        (v) => setState(() => name = v),
                      ),
                      field(
                        tr('Bio', '一句话简介'),
                        bio,
                        80,
                        (v) => setState(() => bio = v),
                        hint: tr('A little about you', '一句话介绍自己'),
                      ),
                      if (ai) ...[
                        field(
                          tr('Card tagline · Upper', '名片短句 · 上方'),
                          tag2,
                          10,
                          (v) => setState(() => tag2 = v),
                          hint: tr('tell me', '说给我听'),
                          counter: tr('5 Han / 10 Latin', '5 个汉字 / 10 个英文字符'),
                          tooLong: longUpper,
                        ),
                        const SizedBox(height: 10),
                        field(
                          tr('Card tagline · Lower right', '名片短句 · 右下角'),
                          tag,
                          20,
                          (v) => setState(() => tag = v),
                          hint: tr('ask me anything', '什么都可以问我'),
                          counter: tr('10 Han / 20 Latin', '10 个汉字 / 20 个英文字符'),
                          tooLong: longLower,
                        ),
                      ],
                      if (error != null)
                        Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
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
}
