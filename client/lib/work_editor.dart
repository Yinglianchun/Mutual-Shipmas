part of 'main.dart';

class _WorkEditor extends StatefulWidget {
  final Obj profile;
  final Obj? work;
  final _Translate tr;
  final Future<void> Function(Obj) save;

  const _WorkEditor({
    required this.profile,
    this.work,
    required this.tr,
    required this.save,
  });

  @override
  State<_WorkEditor> createState() => _WorkEditorState();
}

class _WorkEditorState extends State<_WorkEditor> {
  final form = GlobalKey<FormState>();
  String title = '', note = '', github = '', demo = '';
  String? cover, error;
  bool saving = false, processing = false;
  _Translate get tr => widget.tr;
  bool get editing => widget.work != null;

  @override
  void initState() {
    super.initState();
    final work = widget.work;
    if (work == null) return;
    title = work['title'];
    note = work['note'];
    cover = work['coverImage'];
    github = work['githubUrl'] ?? '';
    demo = work['demoUrl'] ?? '';
  }

  void pickCover() {
    FocusManager.instance.primaryFocus?.unfocus();
    const types = ['image/jpeg', 'image/png', 'image/webp'];
    final input = web.HTMLInputElement()
      ..type = 'file'
      ..accept = types.join(',');
    input.onChange.first.then((_) async {
      final file = input.files?.item(0);
      if (!mounted || file == null || saving || processing) return;
      setState(() {
        processing = true;
        error = null;
      });
      try {
        if (!types.contains(file.type)) throw const FormatException();
        final data = await _preparePhoto(file);
        if (mounted && data != null) setState(() => cover = data);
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
    input.click();
  }

  String? checkLink(String? value, {bool repo = false}) {
    final text = value!.trim();
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    if (uri == null ||
        uri.scheme != 'https' ||
        !uri.host.contains('.') ||
        uri.host.endsWith('.localhost') ||
        text.length > 2048 ||
        text.length > 2048 ||
        !RegExp(
          r'^https://[^/?#@]+(?:[/?#]|$)',
          caseSensitive: false,
        ).hasMatch(text) ||
        RegExp(r'[\s\\\x00-\x1f\x7f]|%(?![a-fA-F0-9]{2})').hasMatch(text)) {
      return tr(
        'Use an HTTPS link without login details.',
        '请填写不含登录信息的 HTTPS 链接。',
      );
    }
    if (repo &&
        !RegExp(
          r'^https://github\.com/[a-z0-9-]+/[a-z0-9._-]+(?:[/?#].*)?$',
          caseSensitive: false,
        ).hasMatch(text)) {
      return tr(
        'Use https://github.com/owner/repo',
        '请填写 https://github.com/作者/仓库名',
      );
    }
    return null;
  }

  Future<void> publish() async {
    if (saving || processing || !form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final work = widget.work;
      final changes = <String, dynamic>{
        if (title != work?['title']) 'title': title,
        if (note != work?['note']) 'note': note,
        if (cover != work?['coverImage']) 'coverImage': cover ?? '',
        if (github != (work?['githubUrl'] ?? '')) 'githubUrl': github,
        if (demo != (work?['demoUrl'] ?? '')) 'demoUrl': demo,
      };
      if (changes.isNotEmpty) {
        if (work != null) changes['workId'] = work['id'];
        await widget.save(changes);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted)
        setState(() {
          error = tr(
            'Couldn’t save. Check your links and try again.',
            '未能保存，请检查链接后重试。',
          );
          saving = false;
        });
    }
  }

  Widget field(
    String label,
    String value,
    ValueChanged<String> change, {
    int? limit,
    String? hint,
    bool repo = false,
  }) {
    final body = limit == 2000;
    return TextFormField(
      initialValue: value,
      enabled: !saving,
      minLines: body ? 4 : 1,
      maxLines: body ? 8 : 1,
      keyboardType: limit == null
          ? TextInputType.url
          : body
          ? TextInputType.multiline
          : TextInputType.text,
      textInputAction: body ? TextInputAction.newline : TextInputAction.next,
      autovalidateMode: AutovalidateMode.onUnfocus,
      validator: (value) {
        if (limit == null) return checkLink(value, repo: repo);
        final text = value!.trim();
        if (text.isEmpty) return tr('Required', '请填写此项');
        if (text.length > limit)
          return tr('Up to $limit characters', '最多 $limit 个字符');
        return null;
      },
      onChanged: (value) => change(value.trim()),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        alignLabelWithHint: body,
        errorMaxLines: 2,
        filled: true,
        fillColor: paper,
        border: OutlineInputBorder(
          borderSide: BorderSide.none,
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final busy = saving || processing;
    final p = widget.profile;
    final author = "${p['name']}  @${p['handle'] ?? p['id']}";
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
                    tooltip: tr('Cancel', '取消'),
                    onPressed: saving ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  Expanded(
                    child: Text(
                      editing
                          ? tr('Edit work', '编辑作品')
                          : tr('New work', '添加作品'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 19,
                      ),
                    ),
                  ),
                  Press(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      onPressed: busy ? null : publish,
                      child: saving
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              editing ? tr('Save', '保存') : tr('Publish', '发布'),
                            ),
                    ),
                  ),
                ],
              ),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(top: 12, bottom: 20),
                  child: Form(
                    key: form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            _Portrait(
                              name: p['name'],
                              photo: p['avatar'],
                              ai: true,
                              size: 40,
                              color: ink,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    author,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    tr(
                                      'Public on this AI’s profile',
                                      '所有人都能在这个 AI 的主页看到作品。',
                                    ),
                                    style: const TextStyle(
                                      color: Colors.black54,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        field(
                          tr('Title', '作品标题'),
                          title,
                          (v) => title = v,
                          limit: 80,
                        ),
                        const SizedBox(height: 12),
                        field(
                          tr('Work text', '作品正文'),
                          note,
                          (v) => note = v,
                          limit: 2000,
                        ),
                        const SizedBox(height: 16),
                        if (cover != null)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: ColoredBox(
                              color: paper,
                              child: Image(
                                image: _photoSource(cover!),
                                height: 160,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        Wrap(
                          alignment: WrapAlignment.center,
                          children: [
                            TextButton.icon(
                              onPressed: busy ? null : pickCover,
                              icon: processing
                                  ? const SizedBox.square(
                                      dimension: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.add_photo_alternate_outlined,
                                    ),
                              label: Text(
                                cover == null
                                    ? tr('Add cover (optional)', '添加封面（选填）')
                                    : tr('Change cover', '更换封面'),
                              ),
                            ),
                            if (cover != null)
                              TextButton(
                                onPressed: busy
                                    ? null
                                    : () => setState(() => cover = null),
                                child: Text(tr('Remove cover', '移除封面')),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        field(
                          tr('GitHub repository (optional)', 'GitHub 仓库（选填）'),
                          github,
                          (v) => github = v,
                          hint: 'https://github.com/owner/repo',
                          repo: true,
                        ),
                        const SizedBox(height: 12),
                        field(
                          tr('Demo link (optional)', '演示链接（选填）'),
                          demo,
                          (v) => demo = v,
                          hint: 'https://',
                        ),
                      ],
                    ),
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
