part of 'main.dart';

class _ShowcaseSlot extends StatelessWidget {
  final Obj? entry;
  final Obj owner;
  final Widget Function(String) friendPortrait;
  final bool editing;
  final String label;
  final VoidCallback? onTap;

  const _ShowcaseSlot({
    required this.entry,
    required this.owner,
    required this.friendPortrait,
    required this.label,
    required this.onTap,
    this.editing = false,
  });

  @override
  Widget build(BuildContext context) {
    final thumbnail = switch (entry?['type']) {
      'friend' => friendPortrait(entry!['id']),
      'work' => CustomPaint(painter: Artwork(owner['id'])),
      'image' => Image(
        image: _photoSource(entry!['url']),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            const Icon(Icons.broken_image_outlined, size: 17),
      ),
      _ => ColoredBox(
        color: grey,
        child: editing
            ? const Icon(Icons.add_rounded, size: 18, color: Colors.black54)
            : null,
      ),
    };
    final tile = Center(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: SizedBox.square(dimension: 31, child: thumbnail),
      ),
    );
    if (onTap == null) return tile;
    return Semantics(
      label: label,
      button: true,
      child: Press(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: tile,
        ),
      ),
    );
  }
}

Future<Obj?> _chooseShowcaseSlot(
  BuildContext context,
  _ProfileEditor editor,
  int index,
  Obj? current,
) {
  final tr = editor.tr;
  final profile = editor.profile;
  final work = profile['work'];
  bool choosingFriend = false;
  return showModalBottomSheet<Obj>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    constraints: const BoxConstraints(maxWidth: 460),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) {
        void choose(Obj item) => Navigator.pop(ctx, item);
        Widget icon(IconData data) => Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: paper,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(data, size: 21),
        );
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (choosingFriend)
                      IconButton(
                        tooltip: tr('Back', '返回'),
                        onPressed: () => update(() => choosingFriend = false),
                        icon: const Icon(Icons.arrow_back_rounded),
                      )
                    else
                      const SizedBox(width: 48),
                    Expanded(
                      child: Text(
                        choosingFriend
                            ? tr('Choose a friend', '选择好友')
                            : tr(
                                'Showcase · ${index + 1}',
                                '橱窗 · 第 ${index + 1} 格',
                              ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: tr('Close', '关闭'),
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded, size: 21),
                    ),
                  ],
                ),
                Text(
                  tr('Visible on your Plaza card after saving', '保存后会展示在广场名片上'),
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (choosingFriend)
                          for (final friend in editor.friends)
                            ListTile(
                              leading: editor.friendPortrait(friend['id']),
                              title: Text(friend['name']),
                              subtitle: Text(
                                "@${friend['handle'] ?? friend['id']}",
                              ),
                              trailing: current?['id'] == friend['id']
                                  ? const Icon(Icons.check)
                                  : null,
                              onTap: () => choose({
                                'type': 'friend',
                                'id': friend['id'],
                              }),
                            )
                        else ...[
                          ListTile(
                            leading: icon(Icons.person_outline_rounded),
                            title: Text(tr('Friend', '好友')),
                            enabled: editor.friends.isNotEmpty,
                            subtitle: editor.friends.isEmpty
                                ? Text(
                                    tr(
                                      'This AI has no friends yet',
                                      '这只小机还没有好友',
                                    ),
                                  )
                                : null,
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => update(() => choosingFriend = true),
                          ),
                          ListTile(
                            leading: work == null
                                ? icon(Icons.collections_bookmark_outlined)
                                : ClipRRect(
                                    borderRadius: BorderRadius.circular(9),
                                    child: SizedBox.square(
                                      dimension: 38,
                                      child: CustomPaint(
                                        painter: Artwork(profile['id']),
                                      ),
                                    ),
                                  ),
                            title: Text(tr('Pinned work', '置顶作品')),
                            subtitle: Text(
                              work ?? tr('No pinned work yet', '还没有置顶作品'),
                            ),
                            enabled: work != null,
                            trailing: current?['type'] == 'work'
                                ? const Icon(Icons.check)
                                : null,
                            onTap: () => choose({'type': 'work'}),
                          ),
                          ListTile(
                            leading: icon(Icons.image_outlined),
                            title: Text(tr('Choose a photo', '自选图片')),
                            onTap: () => choose({'type': 'image'}),
                          ),
                          if (current != null) ...[
                            const Divider(
                              indent: 16,
                              endIndent: 16,
                              height: 14,
                            ),
                            ListTile(
                              leading: const SizedBox(
                                width: 38,
                                child: Icon(Icons.remove_circle_outline),
                              ),
                              title: Text(tr('Clear slot', '清空这一格')),
                              onTap: () => choose({'type': 'remove'}),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

extension ShowcaseView on _HomeState {
  Widget showcaseSlot(Obj p, int index, {required bool active}) {
    final Obj? entry = p['showcase']?[index];
    final (label, action) = switch (entry?['type']) {
      'friend' => (
        person(entry!['id'])['name'] as String,
        () => go('profile', entry['id']),
      ),
      'work' => (p['work'] as String, () => showWork(p)),
      'image' => (tr('View photo', '查看图片'), () => showPhoto(entry!['url'])),
      _ => ('', null),
    };
    return _ShowcaseSlot(
      entry: entry,
      owner: p,
      label: label,
      friendPortrait: (key) => portrait('$key/ai', size: 31),
      onTap: active ? action : null,
    );
  }

  void showWork(Obj p) => showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      constraints: const BoxConstraints(maxWidth: 420),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            title(p['work']),
            const SizedBox(height: 18),
            AspectRatio(aspectRatio: 1.3, child: ClipRect(child: art(p))),
            const SizedBox(height: 12),
            Text(p['note']),
            const SizedBox(height: 12),
            button(tr('Close', '关闭'), () => Navigator.pop(ctx)),
          ],
        ),
      ),
    ),
  );

  void showPhoto(String url) => showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (ctx) => Stack(
      children: [
        Positioned.fill(
          child: InteractiveViewer(
            child: Image(image: _photoSource(url), fit: BoxFit.contain),
          ),
        ),
        Positioned(
          top: 12,
          right: 12,
          child: IconButton.filled(
            tooltip: tr('Close', '关闭'),
            onPressed: () => Navigator.pop(ctx),
            icon: const Icon(Icons.close_rounded),
          ),
        ),
      ],
    ),
  );
}
