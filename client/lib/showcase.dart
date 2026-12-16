part of 'main.dart';

const _showcaseModes = ['friend', 'work', 'image'];
typedef _Translate = String Function(String, String);
String _showcaseLabel(String? mode, _Translate tr) => switch (mode) {
  'friend' => tr('My circle', '关系圈'),
  'work' => tr('Works', '作品'),
  'image' => tr('Photos', '照片'),
  _ => tr('Showcase', '橱窗'),
};

List<Obj> _worksOf(Obj p) => (p['works'] as List? ?? const []).cast<Obj>();
Obj? _slotWork(Obj owner, Obj? entry) => entry?['type'] == 'work'
    ? _worksOf(owner).where((w) => w['id'] == entry!['id']).firstOrNull
    : null;
Widget _coverFor(Obj owner, Obj work) {
  final fallback = WorkCover(owner['id'], work['cover']);
  final url = work['coverImage'];
  if (url == null) return fallback;
  return Image(
    image: _photoSource(url),
    fit: BoxFit.cover,
    errorBuilder: (_, _, _) => fallback,
  );
}

String _handle(Obj p) => "@${p['handle'] ?? p['id']}";

class _ShowcaseSlot extends StatelessWidget {
  final Obj? entry, friend;
  final Obj owner;
  final Widget Function(String) friendPortrait;
  final bool editing;
  final String label;
  final VoidCallback? onTap;

  const _ShowcaseSlot({
    required this.entry,
    required this.friend,
    required this.owner,
    required this.friendPortrait,
    required this.label,
    required this.onTap,
    this.editing = false,
  });

  @override
  Widget build(BuildContext context) {
    final work = _slotWork(owner, entry);
    final thumbnail = switch (entry?['type']) {
      'friend' when friend != null => friendPortrait(friend!['id']),
      'work' when work != null => _coverFor(owner, work),
      'image' => _ProfilePhoto(
        entry!['url'],
        fallback: const Icon(Icons.broken_image_outlined, size: 17),
      ),
      _ => ColoredBox(
        color: grey,
        child: editing
            ? const Icon(Icons.add_rounded, size: 18, color: Colors.black54)
            : null,
      ),
    };
    final tile = Column(
      children: [
        const SizedBox(height: 2),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: SizedBox.square(dimension: 31, child: thumbnail),
        ),
        if (friend != null) ...[
          const SizedBox(height: 2),
          Tooltip(
            message: _handle(friend!),
            child: Text(
              _handle(friend!),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                fontFamily: 'Inria',
                fontSize: 9,
                height: 1,
                color: Color(0xff484644),
              ),
            ),
          ),
        ],
      ],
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

Widget _libraryRow(Obj owner, Obj work, VoidCallback tap, {Widget? trailing}) {
  return ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    leading: ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: SizedBox.square(dimension: 48, child: _coverFor(owner, work)),
    ),
    title: Row(
      children: [
        Flexible(
          child: Text(
            work['title'],
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _workTitle(work['title'], 21),
          ),
        ),
        if (work['pinned'] == true)
          const Padding(
            padding: EdgeInsets.only(left: 6),
            child: Icon(
              Icons.push_pin_rounded,
              size: 13,
              color: Colors.black45,
            ),
          ),
      ],
    ),
    subtitle: Text(
      work['note'],
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(color: Color(0xff717171), fontSize: 13),
    ),
    trailing: trailing,
    onTap: tap,
  );
}

Widget _sheetBody(
  BuildContext ctx,
  _Translate tr,
  String heading, {
  VoidCallback? back,
  String? subtitle,
  required List<Widget> items,
}) {
  return SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (back != null)
                IconButton(
                  tooltip: tr('Back', '返回'),
                  onPressed: back,
                  icon: const Icon(Icons.arrow_back_rounded),
                )
              else
                const SizedBox(width: 48),
              Expanded(
                child: Text(
                  heading,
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
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Colors.black54),
              ),
            ),
          const SizedBox(height: 10),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: items,
            ),
          ),
        ],
      ),
    ),
  );
}

Future<Obj?> _chooseShowcase(
  BuildContext context,
  _ProfileEditor editor,
  Map<String, List<Obj?>> rows,
  String? mode,
  int? index,
) {
  final tr = editor.tr;
  final profile = editor.profile;
  final works = _worksOf(profile);
  final switching = index == null;
  String? section = switching ? null : mode;
  return showModalBottomSheet<Obj>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    constraints: const BoxConstraints(maxWidth: 460),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) {
        void choose(Obj item) => Navigator.pop(ctx, item);
        final row = rows[section];
        final current = index == null ? null : row?[index];
        Widget? mark(String id) {
          if (current?['id'] == id) return const Icon(Icons.check_rounded);
          final n = row?.indexWhere((e) => e?['id'] == id) ?? -1;
          return n < 0
              ? null
              : Text(
                  tr('Slot ${n + 1}', '第 ${n + 1} 格'),
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                );
        }

        Widget option(
          String key,
          IconData icon,
          String title, {
          String? unavailable,
        }) {
          final count = rows[key]!.whereType<Obj>().length;
          return ListTile(
            leading: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 21),
            ),
            title: Text(title),
            subtitle: unavailable != null ? Text(unavailable) : null,
            enabled: unavailable == null,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (count > 0)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      '$count / 3',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.black54,
                      ),
                    ),
                  ),
                if (switching && key == mode)
                  const Icon(Icons.check_rounded)
                else if (!switching && key != 'image')
                  const Icon(Icons.chevron_right_rounded),
              ],
            ),
            onTap: () {
              if (switching) {
                choose({'mode': key});
              } else if (key == 'image') {
                choose({'type': 'image'});
              } else {
                update(() => section = key);
              }
            },
          );
        }

        final heading = switch (section) {
          'work' => tr('Choose a work', '选择作品'),
          'friend' => tr('Choose a friend', '选择好友'),
          'image' => tr('Photo · ${index! + 1}', '照片 · 第 ${index + 1} 格'),
          _ =>
            switching
                ? tr('Showcase', '橱窗摆法')
                : tr('Showcase · ${index + 1}', '橱窗 · 第 ${index + 1} 格'),
        };
        return AnimatedSize(
          duration: motion(ctx, 200),
          curve: glide,
          alignment: Alignment.topCenter,
          child: _sheetBody(
            ctx,
            tr,
            heading,
            back: section != null && mode == null
                ? () => update(() => section = null)
                : null,
            subtitle: switching
                ? tr(
                    'One row is visible. Your other rows stay saved.',
                    '名片只展示一排，其他摆法会为你保留。',
                  )
                : section == null
                ? tr('Choose one type for all three slots.', '三个格子使用同一种摆法。')
                : tr('Visible on your Plaza card after saving', '保存后会展示在广场名片上'),
            items: [
              if (section == null) ...[
                option(
                  'friend',
                  Icons.person_outline_rounded,
                  tr('Friends', '好友'),
                  unavailable: editor.friends.isEmpty
                      ? tr('This AI has no friends yet', '这个 AI 还没有好友')
                      : null,
                ),
                option(
                  'work',
                  Icons.collections_bookmark_outlined,
                  tr('Works', '作品'),
                  unavailable: works.isEmpty
                      ? tr('This AI has no works yet', '这个 AI 还没有作品')
                      : null,
                ),
                option('image', Icons.image_outlined, tr('My photos', '自选图片')),
              ] else if (section == 'friend')
                for (final f in editor.friends)
                  ListTile(
                    leading: editor.friendPortrait(f['id']),
                    title: Text(f['name']),
                    subtitle: Text(_handle(f)),
                    trailing: mark(f['id']),
                    onTap: () => choose({'type': 'friend', 'id': f['id']}),
                  )
              else if (section == 'work')
                for (final work in works)
                  _libraryRow(
                    profile,
                    work,
                    () => choose({'type': 'work', 'id': work['id']}),
                    trailing: mark(work['id']),
                  )
              else
                ListTile(
                  leading: const Icon(Icons.image_outlined),
                  title: Text(tr('Replace photo', '更换图片')),
                  onTap: () => choose({'type': 'image'}),
                ),
              if (current != null) ...[
                const Divider(indent: 16, endIndent: 16, height: 14),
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
          ),
        );
      },
    ),
  );
}

extension ShowcaseView on _HomeState {
  Widget showcaseSlot(Obj p, int index, {required bool active}) {
    final Obj? entry = p['showcase']?[index];
    final friend = entry?['type'] == 'friend' ? person(entry!['id']) : null;
    final work = _slotWork(p, entry);
    final (label, action) = switch (entry?['type']) {
      'friend' when friend != null => (
        _handle(friend),
        () => go('profile', friend['id']),
      ),
      'work' when work != null => (
        work['title'] as String,
        () => showWork(p, work),
      ),
      'image' => (tr('View photo', '查看图片'), null),
      _ => ('', null),
    };
    final slot = _ShowcaseSlot(
      entry: entry,
      friend: friend,
      owner: p,
      label: label,
      friendPortrait: (key) => portrait('$key/ai', size: 31),
      onTap: active ? action : null,
    );
    if (active && entry?['type'] == 'image') {
      return Semantics(
        label: label,
        child: _PhotoLink(entry!['url'], tr('Close', '关闭'), child: slot),
      );
    }
    return slot;
  }

  Future<void> showWorks(Obj p) async {
    final work = await showModalBottomSheet<Obj>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      constraints: const BoxConstraints(maxWidth: 460),
      builder: (ctx) => _sheetBody(
        ctx,
        tr,
        tr('All works', '全部作品'),
        items: [
          for (final w in _worksOf(p))
            _libraryRow(
              p,
              w,
              () => Navigator.pop(ctx, w),
              trailing: const Icon(Icons.chevron_right_rounded),
            ),
        ],
      ),
    );
    if (mounted && work != null) showWork(p, work);
  }

  void showWork(Obj p, Obj work) => showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      constraints: const BoxConstraints(maxWidth: 420),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _handle(p),
                        style: _type,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 5),
                      Text(work['title'], style: _workTitle(work['title'], 31)),
                    ],
                  ),
                ),
                if (p['id'] == id || data!['managed']?.contains(p['id']) == true)
                  _WindowPress(
                    child: IconButton(
                      tooltip: tr('Edit work', '编辑作品'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        addWork(ownerId: p['id'], work: work);
                      },
                      icon: const Icon(Icons.edit_outlined, size: 21),
                    ),
                  ),
                _WindowPress(
                  child: IconButton(
                    tooltip: tr('Close', '关闭'),
                    onPressed: () => Navigator.pop(ctx),
                    style: IconButton.styleFrom(
                      overlayColor: Colors.transparent,
                      padding: EdgeInsets.zero,
                      minimumSize: const Size.square(48),
                    ),
                    icon: const DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: grey,
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(7),
                        child: Icon(Icons.close_rounded, size: 17),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (work['coverImage'] != null)
              _PhotoLink(
                work['coverImage'],
                tr('Close', '关闭'),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(ctx).height * .38,
                    ),
                    child: Image(
                      image: _photoSource(work['coverImage']),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              )
            else
              AspectRatio(
                aspectRatio: 1.3,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: _coverFor(p, work),
                ),
              ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: SelectableText(
                work['note'],
                style: const TextStyle(height: 1.5, color: Color(0xff5f5f5f)),
              ),
            ),
            if (work['githubUrl'] != null || work['demoUrl'] != null) ...[
              const SizedBox(height: 14),
              const Divider(height: 1, color: grey),
              for (final (key, label) in [
                ('githubUrl', 'GitHub'),
                ('demoUrl', tr('Live demo', '在线演示')),
              ])
                if (work[key] != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      label,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      work[key].toString().replaceFirst('https://', ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                    onTap: () => web.window.open(
                      work[key],
                      '_blank',
                      'noopener,noreferrer',
                    ),
                  ),
            ],
            const SizedBox(height: 5),
          ],
        ),
      ),
    ),
  );
}

// Keep the original slot laid out but let only one copy of the image travel.
class _PhotoLink extends StatefulWidget {
  const _PhotoLink(
    this.url,
    this.close, {
    this.radius = 8,
    required this.child,
  });
  final double radius;
  final String url, close;
  final Widget child;

  @override
  State<_PhotoLink> createState() => _PhotoLinkState();
}

class _PhotoLinkState extends State<_PhotoLink> {
  bool lifted = false;

  Future<void> open() async {
    if (lifted) return;
    final box = context.findRenderObject()! as RenderBox;
    final axis =
        box.localToGlobal(Offset(box.size.width, 0)) -
        box.localToGlobal(Offset.zero);
    final scale = axis.distance / box.size.width;
    final from = Rect.fromCenter(
      center: box.localToGlobal(box.size.center(Offset.zero)),
      width: axis.distance,
      height: box.size.height * scale,
    );
    final route = PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: true,
      barrierLabel: widget.close,
      transitionDuration: motion(context, 350),
      reverseTransitionDuration: motion(context, 265),
      pageBuilder: (_, animation, _) => _PhotoViewer(
        image: _photoSource(widget.url),
        from: from,
        radius: widget.radius * scale,
        angle: axis.direction,
        animation: animation,
        close: widget.close,
      ),
    );
    setState(() => lifted = true);
    try {
      await Navigator.of(context, rootNavigator: true).push(route);
      await route.completed;
    } finally {
      if (mounted) setState(() => lifted = false);
    }
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.zoomIn,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: open,
      child: Opacity(opacity: lifted ? 0 : 1, child: widget.child),
    ),
  );
}

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({
    required this.image,
    required this.from,
    required this.radius,
    required this.angle,
    required this.animation,
    required this.close,
  });

  final ImageProvider image;
  final Rect from;
  final double radius, angle;
  final Animation<double> animation;
  final String close;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer>
    with SingleTickerProviderStateMixin {
  final zoom = TransformationController();
  late final pull = AnimationController.unbounded(vsync: this);
  late final progress = CurvedAnimation(
    parent: widget.animation,
    curve: const Cubic(.22, .78, .22, 1),
    reverseCurve: const Cubic(.38, 0, .68, .24),
  );
  late final stream = widget.image.resolve(ImageConfiguration.empty);
  late final listener = ImageStreamListener((info, _) {
    final size = Size(
      info.image.width.toDouble(),
      info.image.height.toDouble(),
    );
    info.dispose();
    if (size != natural) setState(() => natural = size);
  }, onError: (_, _) {});
  Size? natural;
  Offset? startAt;
  double tilt = 0;

  @override
  void initState() {
    super.initState();
    stream.addListener(listener);
  }

  @override
  void dispose() {
    stream.removeListener(listener);
    progress.dispose();
    pull.dispose();
    zoom.dispose();
    super.dispose();
  }

  void start(ScaleStartDetails details) {
    if (details.pointerCount != 1 || zoom.value.getMaxScaleOnAxis() > 1.001)
      return;
    pull.stop();
    startAt = details.focalPoint - Offset(tilt * pull.value, pull.value);
  }

  void update(ScaleUpdateDetails details) {
    if (startAt == null) return;
    if (details.pointerCount != 1 || details.scale != 1) {
      startAt = null;
      pull.value = 0;
      return;
    }
    final delta = details.focalPoint - startAt!;
    tilt = (delta.dx / math.max(1.0, delta.dy)).clamp(-1.0, 1.0);
    pull.value = math.max(0.0, delta.dy);
  }

  void end(ScaleEndDetails details) {
    if (startAt == null) return;
    startAt = null;
    if (pull.value <= 0) return;
    final velocity = details.velocity.pixelsPerSecond.dy;
    final threshold = math.min(155.0, MediaQuery.sizeOf(context).height * .19);
    if (details.pointerCount == 0 &&
        (pull.value > threshold || (pull.value > 18 && velocity > 850))) {
      Navigator.pop(context);
    } else if (MediaQuery.disableAnimationsOf(context)) {
      pull.value = 0;
    } else {
      pull.animateWith(
        SpringSimulation(
          const SpringDescription(mass: 1, stiffness: 365, damping: 32),
          pull.value,
          0,
          velocity.clamp(-1300.0, 1300.0),
          snapToEnd: true,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final center = screen.center(Offset.zero);
    final size = applyBoxFit(
      BoxFit.contain,
      natural ?? screen,
      screen,
    ).destination;
    return AnimatedBuilder(
      animation: Listenable.merge([progress, pull]),
      child: Image(
        image: widget.image,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            const Icon(Icons.broken_image_outlined, color: Colors.white),
      ),
      builder: (_, image) {
        final t = progress.value;
        final drag = (pull.value / screen.height * 2).clamp(0.0, 1.0);
        final scale = 1 - .22 * drag;
        var target = Rect.fromCenter(
          center: center.translate(tilt * pull.value, pull.value),
          width: size.width * scale,
          height: size.height * scale,
        );
        // Preserve the current pan and magnification when closing a zoomed photo.
        if (widget.animation.status == AnimationStatus.reverse) {
          target = MatrixUtils.transformRect(zoom.value, target);
        }
        final photo = Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fromRect(
              rect: Rect.lerp(widget.from, target, t)!,
              child: Transform.rotate(
                angle: widget.angle * (1 - t),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(
                    widget.radius * (1 - t) + 14 * drag * t,
                  ),
                  child: image,
                ),
              ),
            ),
          ],
        );
        return ColoredBox(
          color: Colors.black.withValues(alpha: t * (1 - .8 * drag)),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (widget.animation.isCompleted)
                InteractiveViewer(
                  transformationController: zoom,
                  onInteractionStart: start,
                  onInteractionUpdate: update,
                  onInteractionEnd: end,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (e) {
                      if (!target.contains(e.localPosition) &&
                          zoom.value.getMaxScaleOnAxis() <= 1.001 &&
                          widget.animation.isCompleted)
                        Navigator.pop(context);
                    },
                    child: photo,
                  ),
                )
              else
                photo,
              Positioned(
                top: 12 + MediaQuery.paddingOf(context).top,
                right: 12,
                child: Opacity(
                  opacity: t * (1 - drag),
                  child: IconButton(
                    style: IconButton.styleFrom(
                      minimumSize: const Size.square(52),
                      foregroundColor: Colors.white,
                      backgroundColor: const Color(0x36000000),
                      overlayColor: const Color(0x25ffffff),
                    ),
                    tooltip: widget.close,
                    onPressed: widget.animation.isCompleted
                        ? () => Navigator.pop(context)
                        : null,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
