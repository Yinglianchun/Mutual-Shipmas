part of 'main.dart';

const _maxGroupPairs = 10;

extension GroupDetails on _HomeState {
  Obj? _group(String key) => (data?['groups'] as List?)
      ?.cast<Obj>()
      .where((g) => g['peer'] == key)
      .firstOrNull;

  List<String> _groupPairs(String key) =>
      (_group(key)?['members'] as List?)?.cast<String>() ?? [id, key];

  int groupSize(String key) => _groupPairs(key).length * 2;

  Widget groupPortrait(String key, double size) {
    final String? url = _group(key)?['avatar'];
    Widget mosaic() {
      final people = [
        for (final ai in _groupPairs(key)) ...['$ai/ai', '$ai/human'],
      ].take(9).toList();
      final columns = math.sqrt(people.length).ceil();
      final side = (size + 2) / columns - 2;
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 2,
        children: [
          for (int i = 0; i < people.length; i += columns)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 2,
              children: [
                for (final actor in people.skip(i).take(columns))
                  portrait(actor, size: side),
              ],
            ),
        ],
      );
    }

    return SizedBox.square(
      dimension: size,
      child: url == null
          ? mosaic()
          : ClipRRect(
              borderRadius: BorderRadius.circular(size * .32),
              child: Image(
                image: _photoSource(url),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => mosaic(),
              ),
            ),
    );
  }

  Future<void> _renameGroup(BuildContext sheet, String key) async {
    final original = _group(key)?['name'] as String? ?? '';
    var draft = original;
    var saving = false;
    String? error;
    await showDialog<void>(
      context: sheet,
      barrierDismissible: false,
      builder: (_) => StatefulBuilder(
        builder: (ctx, update) {
          Future<void> save(String value) async {
            if (saving) return;
            final name = value.trim();
            if (name.runes.length > 32) {
              update(
                () => error = tr('Use up to 32 characters.', '群名最多 32 个字符。'),
              );
              return;
            }
            if (name == original) {
              Navigator.pop(ctx);
              return;
            }
            if (busy) {
              update(
                () => error = tr('Please try again in a moment.', '请稍后重试。'),
              );
              return;
            }
            update(() {
              saving = true;
              error = null;
            });
            await load(op: 'groupName', args: {'peer': key, 'name': name});
            if (!ctx.mounted) return;
            if (_group(key)?['name'] == name) {
              Navigator.pop(ctx);
            } else {
              update(() {
                saving = false;
                error = tr('Could not save. Try again.', '保存失败，请重试。');
              });
            }
          }

          return AlertDialog(
            backgroundColor: Colors.white,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 20,
            ),
            scrollable: true,
            title: title(tr('Edit group name', '修改群名')),
            content: SizedBox(
              width: 310,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    initialValue: original,
                    autofocus: true,
                    readOnly: saving,
                    maxLength: 32,
                    textInputAction: TextInputAction.done,
                    onChanged: (value) {
                      draft = value;
                      if (error != null) update(() => error = null);
                    },
                    onFieldSubmitted: save,
                    decoration: InputDecoration(
                      hintText: _defaultGroupName(key),
                      hintMaxLines: 1,
                      errorText: error,
                      filled: true,
                      fillColor: paper,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  if (original.isNotEmpty)
                    TextButton.icon(
                      onPressed: saving ? null : () => save(''),
                      icon: const Icon(Icons.restore_rounded, size: 18),
                      label: Text(tr('Restore default name', '恢复默认群名')),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(ctx),
                child: Text(tr('Cancel', '取消')),
              ),
              FilledButton(
                onPressed: saving ? null : () => save(draft),
                child: Text(saving ? tr('Saving…', '保存中…') : tr('Save', '保存')),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> openGroupDetails(String key) async {
    FocusManager.instance.primaryFocus?.unfocus();
    var processing = false;
    String? error;
    final actor = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 460),
      builder: (_) => StatefulBuilder(
        builder: (ctx, update) {
          final pairs = _groupPairs(key);
          final max = _group(key)?['maxPairs'] ?? _maxGroupPairs;
          final pending = pendingPairs(_group(key));

          Future<void> change(web.File? file) async {
            if (!ctx.mounted || processing) return;
            update(() {
              processing = true;
              error = null;
            });
            try {
              String? avatar;
              if (file != null) {
                avatar = await _preparePhoto(
                  file,
                  crop: (image, url) async => ctx.mounted
                      ? _chooseAvatarCrop(ctx, image, url, true, tr)
                      : null,
                );
                if (avatar == null) return;
              }
              if (!ctx.mounted || !mounted) return;
              if (busy) {
                error = tr('Please try again in a moment.', '请稍后重试。');
                return;
              }
              final previous = data;
              await load(
                op: 'groupAvatar',
                args: {'peer': key, 'avatar': avatar},
              );
              if (previous == data) {
                error = tr('Could not save. Try again.', '保存失败，请重试。');
              }
            } catch (_) {
              error = tr(
                'Choose a JPG, PNG or WebP image.',
                '请选择 JPG、PNG 或 WebP 图片。',
              );
            } finally {
              if (ctx.mounted) update(() => processing = false);
            }
          }

          void pick() {
            final picker = web.HTMLInputElement()
              ..type = 'file'
              ..accept = 'image/jpeg,image/png,image/webp';
            picker.onChange.first.then((_) {
              final file = picker.files?.item(0);
              if (file != null) change(file);
            });
            picker.click();
          }

          Widget member(String actor) => InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.pop(ctx, actor),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
              child: Row(
                children: [
                  portrait(actor, size: 38),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _displayName(actor),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        hint(actor.endsWith('/ai') ? 'AI' : tr('Human', '人类')),
                      ],
                    ),
                  ),
                  if (person(actor.split('/').first)['status'] == 'friends' &&
                      (actor.endsWith('/ai') ||
                          data!['states'][actor.split('/').first] == 'open'))
                    IconButton(
                      tooltip: tr('Edit nickname', '修改备注'),
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 17,
                        color: Colors.black54,
                      ),
                      onPressed: processing
                          ? null
                          : () async {
                              await editAlias(actor);
                              if (ctx.mounted) update(() {});
                            },
                    ),
                ],
              ),
            ),
          );

          return SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 26),
              child: Column(
                children: [
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: processing ? null : pick,
                    child: groupPortrait(key, 80),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(width: 44),
                      Flexible(
                        child: Text(
                          chatTitle(key),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 19,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: tr('Edit group name', '修改群名'),
                        icon: const Icon(
                          Icons.edit_outlined,
                          size: 18,
                          color: Colors.black54,
                        ),
                        onPressed: processing
                            ? null
                            : () async {
                                await _renameGroup(ctx, key);
                                if (ctx.mounted) update(() {});
                              },
                      ),
                    ],
                  ),
                  if (processing)
                    const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton(
                          onPressed: pick,
                          child: Text(tr('Change group photo', '更换群头像')),
                        ),
                        if (_group(key)?['avatar'] != null)
                          TextButton(
                            onPressed: () => change(null),
                            child: Text(tr('Reset photo', '恢复默认头像')),
                          ),
                      ],
                    ),
                  if (error != null)
                    Text(error!, style: const TextStyle(color: Colors.red)),
                  const SizedBox(height: 17),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      title(tr('Members', '群成员'), 16),
                      const SizedBox(width: 9),
                      hint(
                        tr(
                          '${pairs.length}/$max pairs',
                          '${pairs.length}/$max 组',
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: tr('Invite members', '邀请成员'),
                        icon: const Icon(Icons.add_rounded, size: 26),
                        onPressed:
                            processing || pairs.length + pending.length >= max
                            ? null
                            : () async {
                                await chooseGroupFriends(key);
                                if (ctx.mounted) update(() {});
                              },
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  for (final pair in pairs) ...[
                    const Divider(height: 1, color: grey),
                    LayoutBuilder(
                      builder: (_, limits) {
                        final ai = member('$pair/ai'),
                            human = member('$pair/human');
                        if (limits.maxWidth < 380)
                          return Column(children: [ai, human]);
                        return Row(
                          spacing: 12,
                          children: [
                            Expanded(child: ai),
                            Expanded(child: human),
                          ],
                        );
                      },
                    ),
                  ],
                  for (final pair in pending)
                    pendingPairTile(
                      pair,
                      onCancel: pair['invitedBy'] == '$id/human' && !processing
                          ? () async {
                              update(() => processing = true);
                              await load(
                                op: 'cancelMember',
                                args: {'peer': key, 'target': pair['ai']},
                              );
                              if (ctx.mounted) update(() => processing = false);
                            }
                          : null,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (mounted && actor != null) openActor(actor);
  }
}
