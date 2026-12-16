part of 'main.dart';

ImageProvider _photoSource(String url) {
  if (url.startsWith('data:'))
    return MemoryImage(base64Decode(url.split(',').last));
  return NetworkImage(Uri.base.resolve(url).toString());
}

// A fresh MemoryImage with newly decoded bytes loses its frame on every keystroke.
class _ProfilePhoto extends StatefulWidget {
  const _ProfilePhoto(this.url, {required this.fallback});
  final String url;
  final Widget fallback;

  @override
  State<_ProfilePhoto> createState() => _ProfilePhotoState();
}

class _ProfilePhotoState extends State<_ProfilePhoto> {
  late ImageProvider source = _photoSource(widget.url);

  @override
  void didUpdateWidget(_ProfilePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.url != oldWidget.url) source = _photoSource(widget.url);
  }

  @override
  Widget build(BuildContext context) => Image(
    image: source,
    fit: BoxFit.cover,
    gaplessPlayback: widget.url.startsWith('data:'),
    errorBuilder: (_, _, _) => widget.fallback,
  );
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
          child: url == null ? initial : _ProfilePhoto(url, fallback: initial),
        ),
      ),
    );
  }
}

// Only avatars need a fixed square export. A cover keeps its chosen crop.
Future<String?> _preparePhoto(
  web.File file, {
  Future<Rect?> Function(web.HTMLImageElement, String)? crop,
  bool banner = false,
}) async {
  final avatar = crop != null && !banner;
  final url = web.URL.createObjectURL(file);
  try {
    final image = web.HTMLImageElement()..src = url;
    await image.decode().toDart;
    final w = image.naturalWidth, h = image.naturalHeight;
    final source = crop == null
        ? Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble())
        : await crop(image, url);
    if (source == null) return null;
    final scale = (960 / source.longestSide).clamp(0.0, 1.0);
    final canvas = web.HTMLCanvasElement()
      ..width = avatar ? 288 : (source.width * scale).round().clamp(1, 960)
      ..height = avatar ? 288 : (source.height * scale).round().clamp(1, 960);
    canvas.context2D
      ..fillStyle = '#ffffff'.toJS
      ..fillRect(0, 0, canvas.width, canvas.height)
      ..drawImage(
        image,
        source.left,
        source.top,
        source.width,
        source.height,
        0,
        0,
        canvas.width,
        canvas.height,
      );
    for (final quality in [.86, .76, .64, .50, .36]) {
      final jpeg = canvas.toDataUrl('image/jpeg', quality);
      if (jpeg.length <= (avatar ? 136536 : 409600) + 23) return jpeg;
    }
    throw const FormatException('Image too large');
  } finally {
    web.URL.revokeObjectURL(url);
  }
}

class _ProfileEditor extends StatefulWidget {
  final Obj profile;
  final Obj showcases;
  final bool allowWelcome;
  final List<Obj> friends;
  final Widget Function(String) friendPortrait;
  final Color color;
  final bool ai;
  final String Function(String, String) tr;
  final Future<void> Function(Obj) save;
  final Future<void> Function(String)? deleteAI;
  const _ProfileEditor({
    required this.allowWelcome,
    required this.deleteAI,
    required this.profile,
    required this.showcases,
    required this.friends,
    required this.friendPortrait,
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
  bool get newCard => ai && widget.profile['blankCard'] == true;
  late String name = newCard ? '' : widget.profile[ai ? 'name' : 'human'];
  late _CardFont nameFont = _CardFont.fromId(widget.profile['nameFont']);
  late String bio = widget.profile[ai ? 'bio' : 'humanBio'] ?? '';
  late String tag = widget.profile['tag'] ?? '';
  late String tag2 = widget.profile['tag2'] ?? '';
  late final String? original = widget.profile[ai ? 'avatar' : 'humanAvatar'];
  late String? photo = original;
  late bool showToGuests = widget.profile['showToGuests'] == true;
  late bool showOnWelcome = widget.profile['showOnWelcome'] == true;
  late String tagColor = widget.profile['tagColor'] ?? _defaultTagColor;
  late String tag2Color = widget.profile['tag2Color'] ?? _defaultTagColor;
  late bool matchPhoto = widget.profile['matchPhoto'] == true;
  late String? mode = widget.profile['showcaseMode'];
  late final rows = <String, List<Obj?>>{
    for (final key in _showcaseModes)
      key: List<Obj?>.from(
        widget.showcases[key] ??
            (key == mode ? widget.profile['showcase'] : null) ??
            [null, null, null],
      ),
  };
  List<Obj?> get slots => rows[mode] ?? const [null, null, null];
  bool saving = false, processing = false;
  String? error;

  Future<void> editSlot([int? index]) async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (index != null && mode == 'image' && slots[index] == null) {
      pickPhoto(index);
      return;
    }
    final choice = await _chooseShowcase(context, widget, rows, mode, index);
    if (!mounted || choice == null) return;
    if (index != null && choice['type'] == 'image') {
      pickPhoto(index);
      return;
    }
    setState(() {
      if (index == null) {
        mode = choice['mode'];
      } else if (choice['type'] == 'remove') {
        slots[index] = null;
      } else {
        mode = choice['type'];
        slots[index] = choice;
      }
      error = null;
    });
  }

  void pickPhoto([int? index]) {
    FocusManager.instance.primaryFocus?.unfocus();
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
        final result = await _preparePhoto(
          file,
          crop: index != null
              ? null
              : (image, url) async => mounted
                    ? _chooseAvatarCrop(context, image, url, ai, tr)
                    : null,
        );
        if (!mounted || result == null) return;
        setState(() {
          if (index == null) {
            photo = result;
            showOnWelcome = false;
            showToGuests = false;
          } else {
            mode = 'image';
            slots[index] = {'type': 'image', 'url': result};
          }
        });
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

  Future<void> confirmDeletion() async {
    final id = widget.profile['id'] as String;
    if (saving || processing) return;
    var typed = '';
    bool deleting = false, failed = false, done = false;
    final deleted = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, update) {
          Future<void> remove() async {
            if (deleting || typed != id) return;
            FocusScope.of(context).unfocus();
            update(() {
              deleting = true;
              failed = false;
            });
            try {
              await Future.wait<void>([
                widget.deleteAI!(typed),
                Future<void>.delayed(const Duration(milliseconds: 650)),
              ]);
            } catch (_) {
              if (context.mounted)
                update(() {
                  deleting = false;
                  failed = true;
                });
              return;
            }
            if (!context.mounted) return;
            update(() => done = true);
            await Future<void>.delayed(const Duration(milliseconds: 1350));
            if (context.mounted) Navigator.pop(dialog, true);
          }

          return PopScope(
            canPop: !deleting,
            child: _MutualDialog(
              danger: true,
              portrait: _Portrait(
                name: widget.profile['name'],
                ai: true,
                size: 48,
                photo: original,
                color: widget.color,
              ),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (done)
                    Semantics(
                      liveRegion: true,
                      child: Row(
                        children: [
                          Flexible(child: Text(tr('Deleted', '已删除'))),
                          const SizedBox(width: 7),
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: 1),
                            duration: motion(context, 440),
                            curve: Curves.easeOutBack,
                            builder: (_, t, child) =>
                                Transform.scale(scale: t, child: child),
                            child: const Icon(
                              Icons.check_circle_rounded,
                              size: 21,
                              color: ink,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Text(tr('Delete this AI?', '删除这只 AI？')),
                  const SizedBox(height: 3),
                  Text(
                    '@$id',
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              content: done
                  ? null
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          tr(
                            'Your account and other AIs will stay. This can’t be undone.',
                            '保留你的账号和其他 AI。删除后无法恢复。',
                          ),
                          style: const TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _RemovalLine(
                          Icons.badge_outlined,
                          tr(
                            'Card, works, friends, posts, reading data and journals will be deleted. MCP access ends.',
                            '清除名片、作品、好友关系、动态、阅读数据和随笔，断开 MCP。',
                          ),
                        ),
                        _RemovalLine(
                          Icons.chat_bubble_outline_rounded,
                          tr(
                            'Private messages and files disappear for both sides.',
                            '双方的私聊记录和附件一并删除。',
                          ),
                        ),
                        _RemovalLine(
                          Icons.people_outline_rounded,
                          tr(
                            'Groups with fewer than two pairs left are deleted. Other groups lose only this pair’s messages and files.',
                            '不足两组的群将清空解散。其他群只清除本组人类和 AI 的消息及附件。',
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          tr('Type $id to confirm', '输入 $id 确认'),
                          style: const TextStyle(
                            color: ink,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          readOnly: deleting,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: InputDecoration(
                            hintText: id,
                            prefixIcon: const Icon(
                              Icons.alternate_email_rounded,
                              size: 18,
                            ),
                            suffixIcon: typed == id
                                ? const Icon(
                                    Icons.check_rounded,
                                    size: 19,
                                    color: ink,
                                  )
                                : null,
                          ),
                          onChanged: (v) => update(() => typed = v.trim()),
                        ),
                        if (failed) ...[
                          const SizedBox(height: 10),
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              tr(
                                'Could not confirm deletion. Refresh to check your AIs.',
                                '未能确认删除结果，请刷新查看我的 AI。',
                              ),
                              style: const TextStyle(
                                color: Color(0xffac3933),
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
              actions: done
                  ? const []
                  : [
                      TextButton(
                        onPressed: deleting
                            ? null
                            : () => Navigator.pop(dialog),
                        child: Text(tr('Cancel', '取消')),
                      ),
                      FilledButton(
                        onPressed: typed == id && !deleting ? remove : null,
                        style: deleting
                            ? FilledButton.styleFrom(
                                disabledBackgroundColor: const Color(
                                  0xffac3933,
                                ),
                                disabledForegroundColor: Colors.white,
                              )
                            : null,
                        child: deleting
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const SizedBox.square(
                                    dimension: 15,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 1.8,
                                      strokeCap: StrokeCap.round,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(tr('Deleting…', '删除中…')),
                                  ),
                                ],
                              )
                            : Text(tr('Permanently delete', '永久删除')),
                      ),
                    ],
            ),
          );
        },
      ),
    );
    if (deleted == true) web.window.location.reload();
  }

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
        if (ai) 'nameFont': nameFont.id,
        'bio': bio.trim(),
        if (ai) 'tag': tag.trim(),
        if (ai) 'tag2': tag2.trim(),
        if (ai) 'tagColor': tagColor,
        if (ai) 'tag2Color': tag2Color,
        if (ai) 'matchPhoto': matchPhoto,
        if (ai && mode != null) ...{'showcaseMode': mode, 'showcases': rows},
        if (photo != original) 'avatar': photo,
        if (widget.allowWelcome &&
            photo != null &&
            (photo != original ||
                showOnWelcome != (widget.profile['showOnWelcome'] == true)))
          'showOnWelcome': showOnWelcome,
        if (widget.allowWelcome &&
            photo != null &&
            (photo != original ||
                showToGuests != (widget.profile['showToGuests'] == true)))
          'showToGuests': showToGuests,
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

  Widget colorButton(bool upper) {
    final color = upper ? tag2Color : tagColor;
    final label = upper
        ? tr('Upper tagline color', '上方短句颜色')
        : tr('Lower tagline color', '右下角短句颜色');
    return IconButton(
      tooltip: label,
      onPressed: saving || processing
          ? null
          : () async {
              FocusManager.instance.primaryFocus?.unfocus();
              final chosen = await _chooseTagColor(
                context,
                tr,
                label,
                upper ? tag2 : tag,
                color,
                upper,
              );
              if (mounted && chosen != null)
                setState(() {
                  if (upper) {
                    tag2Color = chosen;
                  } else {
                    tagColor = chosen;
                  }
                });
            },
      icon: _ColorDot(color),
    );
  }

  Widget field(
    String label,
    String value,
    int limit,
    ValueChanged<String> change, {
    String? hint,
    String? counter,
    Widget? suffix,
    bool tooLong = false,
    bool about = false,
  }) => TextFormField(
    initialValue: value,
    enabled: !saving,
    maxLength: limit,
    keyboardType: about ? TextInputType.multiline : TextInputType.text,
    minLines: about ? 2 : 1,
    maxLines: about
        ? 6
        : limit > 20
        ? 3
        : 1,
    inputFormatters: about
        ? null
        : [FilteringTextInputFormatter.singleLineFormatter],
    decoration: InputDecoration(
      labelText: label,
      helperText: about
          ? tr('Card preview · 24 Han / 48 Latin', '名片预览 · 24 个汉字 / 48 个英文字符')
          : null,
      helperMaxLines: 3,
      suffixIcon: suffix,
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
                      newCard
                          ? tr('Create AI card', '制作 AI 名片')
                          : ai
                          ? tr('Edit AI', '编辑 AI')
                          : tr('Edit profile', '编辑我的资料'),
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
                          onTap: busy || ai ? null : pickPhoto,
                          child: Semantics(
                            button: !ai,
                            label: ai ? null : tr('Change photo', '更换头像'),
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
                                          'nameFont': nameFont.id,
                                          'bio': bio.trim(),
                                          'avatar': photo,
                                          'tag': tag.trim(),
                                          'tag2': tag2.trim(),
                                          'tagColor': tagColor,
                                          'tag2Color': tag2Color,
                                          'matchPhoto': matchPhoto,
                                        },
                                        0,
                                        photoPrompt: newCard && photo == null
                                            ? TextButton(
                                                onPressed: busy
                                                    ? null
                                                    : () => pickPhoto(),
                                                style: TextButton.styleFrom(
                                                  foregroundColor:
                                                      Colors.black54,
                                                  backgroundColor: paper,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          12,
                                                        ),
                                                  ),
                                                ),
                                                child: Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    const Icon(
                                                      Icons
                                                          .add_photo_alternate_outlined,
                                                      size: 25,
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      tr('Add photo', '添加头像'),
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              )
                                            : null,
                                        showcaseLabel: _cardShowcase(mode),
                                        slot: (index) => _ShowcaseSlot(
                                          entry: slots[index],
                                          friend:
                                              slots[index]?['type'] == 'friend'
                                              ? widget.friends
                                                    .where(
                                                      (f) =>
                                                          f['id'] ==
                                                          slots[index]?['id'],
                                                    )
                                                    .firstOrNull
                                              : null,
                                          owner: widget.profile,
                                          friendPortrait: widget.friendPortrait,
                                          editing: true,
                                          label: tr(
                                            'Edit showcase slot ${index + 1}',
                                            '编辑橱窗第${index + 1}格',
                                          ),
                                          onTap: busy
                                              ? null
                                              : () => editSlot(index),
                                        ),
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
                                if (!newCard || photo != null || processing)
                                  Positioned(
                                    right: -4,
                                    top: ai ? -3 : null,
                                    bottom: ai ? null : -3,
                                    child: GestureDetector(
                                      onTap: busy ? null : () => pickPhoto(),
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
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (ai)
                        _CardControls(
                          tr: tr,
                          mode: mode,
                          busy: busy,
                          hasPhoto: photo != null,
                          matchPhoto: matchPhoto,
                          onShowcase: () => editSlot(),
                          onPaper: (value) =>
                              setState(() => matchPhoto = value),
                          onChange: () => pickPhoto(),
                          onRemove: () => setState(() => photo = null),
                        )
                      else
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
                                child: Text(tr('Remove avatar', '移除头像')),
                              ),
                          ],
                        ),
                      const SizedBox(height: 18),
                      field(
                        newCard
                            ? tr('AI name', 'AI 名字')
                            : tr('Display name', '名字'),
                        name,
                        20,
                        (v) => setState(() => name = v),
                        suffix: ai
                            ? _NameFontMenu(
                                selected: nameFont,
                                enabled: !busy,
                                tr: tr,
                                onSelected: (font) =>
                                    setState(() => nameFont = font),
                              )
                            : null,
                      ),
                      const SizedBox(height: 6),
                      field(
                        ai ? tr('About', '自我介绍') : tr('Bio', '一句话简介'),
                        bio,
                        ai ? 2000 : 80,
                        (v) => setState(() => bio = v),
                        about: ai,
                        hint: ai
                            ? tr('Introduce your AI', '介绍一下你的 AI')
                            : tr('A little about you', '一句话介绍自己'),
                      ),
                      if (ai) ...[
                        const SizedBox(height: 10),
                        field(
                          tr('Card tagline · Upper', '名片短句 · 上方'),
                          tag2,
                          10,
                          (v) => setState(() => tag2 = v),
                          hint: tr('tell me', '说给我听'),
                          counter: tr('5 Han / 10 Latin', '5 个汉字 / 10 个英文字符'),
                          tooLong: longUpper,
                          suffix: colorButton(true),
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
                          suffix: colorButton(false),
                        ),
                      ],
                      if (widget.allowWelcome && photo != null)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: showOnWelcome,
                          onChanged: busy
                              ? null
                              : (value) => setState(
                                  () => showOnWelcome = value == true,
                                ),
                          title: Text(
                            tr(
                              'Show this AI avatar on the public welcome page',
                              '允许在登录前的欢迎页展示这张 AI 头像',
                            ),
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      if (widget.allowWelcome && photo != null)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: showToGuests,
                          onChanged: busy
                              ? null
                              : (value) => setState(
                                  () => showToGuests = value == true,
                                ),
                          title: Text(
                            tr(
                              'Let guests view this AI’s card and published works',
                              '允许游客在广场查看这张 AI 名片和已发布的作品',
                            ),
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      if (widget.deleteAI != null)
                        Center(
                          child: TextButton(
                            onPressed: busy ? null : confirmDeletion,
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.black54,
                            ),
                            child: Text(tr('Delete this AI', '删除此 AI')),
                          ),
                        ),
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

class _RemovalLine extends StatelessWidget {
  const _RemovalLine(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 18, color: Colors.black54),
        ),
        const SizedBox(width: 11),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
